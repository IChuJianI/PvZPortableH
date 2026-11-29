import { fileIo, fileUri, ListFileOptions, picker } from '@kit.CoreFileKit';
import { BusinessError, zlib } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { pointer } from '@kit.InputKit';
import sdl from 'libSDL3.so';

const DOMAIN = 0x0000;
const TAG = 'PvZ/IMPORT';
const WINDOW_TAG = 'PvZ/WINDOW';
const CURSOR_TAG = 'PvZ/CURSOR';
const SAVE_TAG = 'PvZ/SAVE';
const PICKER_START_URI = 'file://docs/storage/Users/currentUser/Download';
const WINDOW_PREF_FILE = 'pvz_window_mode';
const WINDOW_PREF_KEY = 'windowed';

@Entry
@Component
struct Index {
  @State private ready: boolean = false;
  // Set once the startup window mode is restored and reported to the game; the
  // XComponent (which starts the game) waits for it.
  @State private windowReady: boolean = false;
  @State private busy: boolean = false;
  @State private status: string = '';

  private filesDir: string = '';
  private cacheDir: string = '';
  private mainWindow: window.Window | undefined = undefined;
  private pollTimer: number = -1;
  private windowId: number = -1;
  // Backstop for anything that still leaves the immersive maximized state while
  // the player wants fullscreen; the ESC shortcut below normally prevents it.
  private desiredFullscreen: boolean = true;
  private lastRefullscreenMs: number = 0;
  // The game's cursor state, mirrored from consumeCursorRequest(); applied only
  // while the pointer is over the game content.
  private gameHovered: boolean = true;
  private cursorVisible: boolean = true;
  private cursorStyle: pointer.PointerStyle = pointer.PointerStyle.DEFAULT;
  private appliedVisible: boolean = true;
  private appliedStyle: pointer.PointerStyle = pointer.PointerStyle.DEFAULT;
  // Edge detector for the minimized -> mute handoff; also covers devices that
  // minimize the window without sending the ability to the background.
  private lastMinimized: boolean = false;
  private lastFocused: boolean = true;
  // True while a save export/import picker flow is running; the poll loop
  // ignores new game requests meanwhile.
  private saveTransferBusy: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext();
    if (context !== undefined) {
      // SDL_GetOpenHarmonyInternalStoragePath() resolves the application-level
      // files dir, not this ability's module dir; write the assets there.
      const app = context.getApplicationContext();
      this.filesDir = app.filesDir;
      this.cacheDir = app.cacheDir;
    }
    this.ready = this.hasAssets();
    this.initWindowMode();
  }

  aboutToDisappear(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  // ---- system window mode (the in-game Full Screen option) ----

  private async initWindowMode(): Promise<void> {
    await this.ensureMainWindow();
    // The game only starts once the XComponent is created; reporting the
    // restored mode first guarantees the game adopts it at startup.
    this.windowReady = true;
    this.pollTimer = setInterval(() => {
      this.pollWindowMode();
      this.pollCursor();
      this.pollSaveTransfer();
    }, 100);
  }

  // Acquires the main window and applies the startup state; retried by the
  // poll loop until it succeeds.
  private async ensureMainWindow(): Promise<void> {
    if (this.mainWindow !== undefined) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      this.mainWindow = await window.getLastWindow(context);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'getLastWindow failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
      return;
    }
    try {
      this.windowId = this.mainWindow.getWindowProperties().id;
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, CURSOR_TAG, 'getWindowProperties failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
    // The game's Full Screen option is persisted; restore the last mode so the
    // window and the in-game checkbox agree from the start.
    const windowed = await this.loadSavedWindowed();
    await this.setFullscreenWindow(!windowed);
    sdl.reportWindowMode(!windowed);
  }

  private async loadSavedWindowed(): Promise<boolean> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return false;
    }
    try {
      const store = await preferences.getPreferences(context, { name: WINDOW_PREF_FILE });
      const saved = await store.get(WINDOW_PREF_KEY, false);
      return saved === true;
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'window preference read failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
      return false;
    }
  }

  private async saveWindowedPref(windowed: boolean): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await preferences.getPreferences(context, { name: WINDOW_PREF_FILE });
      await store.put(WINDOW_PREF_KEY, windowed);
      await store.flush();
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'window preference write failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
  }

  private async pollWindowMode(): Promise<void> {
    if (this.mainWindow === undefined) {
      await this.ensureMainWindow();
      return;
    }
    const request = sdl.consumeWindowModeRequest();
    if (request === 1) {
      await this.setFullscreenWindow(true);
      this.saveWindowedPref(false);
    } else if (request === 2) {
      await this.setFullscreenWindow(false);
      this.saveWindowedPref(true);
    }
    if (this.desiredFullscreen) {
      this.keepFullscreen();
    }
    this.syncWindowState();
  }

  // The OHOS backend knows nothing about desktop focus/minimize, so mirror the
  // main window's state into SDL window events (the game pauses on focus loss
  // or minimize) and mute the game while minimized (SDL's OHAudio backend never
  // pauses by itself; the ability hooks in libSDL3 cover real backgrounding).
  private syncWindowState(): void {
    const win = this.mainWindow;
    if (win === undefined) {
      return;
    }
    let status: window.WindowStatusType = window.WindowStatusType.UNDEFINED;
    let focused = true;
    try {
      status = win.getWindowStatus();
      focused = win.isFocused();
    } catch (e) {
      return;
    }
    const minimized = status === window.WindowStatusType.MINIMIZE;
    sdl.reportWindowState(focused, minimized);
    if (focused !== this.lastFocused) {
      this.lastFocused = focused;
      hilog.info(DOMAIN, WINDOW_TAG, 'window %{public}s', focused ? 'focused' : 'unfocused');
    }
    if (minimized !== this.lastMinimized) {
      this.lastMinimized = minimized;
      hilog.info(DOMAIN, WINDOW_TAG, 'window %{public}s, game audio %{public}s',
        minimized ? 'minimized' : 'restored', minimized ? 'paused' : 'resumed');
      sdl.setAppAudible(!minimized);
    }
  }

  // Window-level ESC shortcut: it claims the key before the default ESC
  // handling (which leaves the immersive window), and the press is handed back
  // to the game so its own ESC menus keep working.
  private onEscapeShortcut(): void {
    if (!this.ready || !this.windowReady) {
      return;
    }
    sdl.sendEscape();
  }

  // The system leaves the immersive maximized state on ESC; since the game
  // still wants fullscreen, switch back. Throttled so a window-manager
  // animation window does not cause repeated calls.
  private keepFullscreen(): void {
    const win = this.mainWindow;
    if (win === undefined) {
      return;
    }
    let status: window.WindowStatusType = window.WindowStatusType.UNDEFINED;
    try {
      status = win.getWindowStatus();
    } catch (e) {
      return;
    }
    if (status !== window.WindowStatusType.FLOATING) {
      return;
    }
    const now = Date.now();
    if (now - this.lastRefullscreenMs < 800) {
      return;
    }
    this.lastRefullscreenMs = now;
    this.setFullscreenWindow(true);
  }

  private async setFullscreenWindow(fullscreen: boolean): Promise<void> {
    const win = this.mainWindow;
    if (win === undefined) {
      return;
    }
    this.desiredFullscreen = fullscreen;
    try {
      if (fullscreen) {
        // Maximized immersive window; the title bar and dock do not appear
        // when the pointer reaches the top/bottom screen edge.
        await win.maximize(window.MaximizePresentation.ENTER_IMMERSIVE_DISABLE_TITLE_AND_DOCK_HOVER);
      } else {
        await win.recover();
      }
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'window mode switch failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
      try {
        await win.setTitleAndDockHoverShown(!fullscreen, !fullscreen);
        await win.setWindowLayoutFullScreen(fullscreen);
      } catch (e2) {
        const err2 = e2 as BusinessError;
        hilog.error(DOMAIN, WINDOW_TAG, 'window mode fallback failed: %{public}s',
          err2.message !== undefined ? err2.message : String(e2));
      }
    }
    try {
      // The windowed title bar only offers minimize/close; fullscreen keeps the
      // default set so a later recover never inherits a hidden button.
      win.setWindowTitleButtonVisible(fullscreen, true, true);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'title button switch failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
    try {
      // The windowed game window has a fixed size; a resize would break the
      // 4:3 presentation the player expects.
      await win.setResizeByDragEnabled(fullscreen);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'resize switch failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
    if (!fullscreen) {
      this.fitWindowedToGameAspect();
    }
  }

  // Windowed mode shows the 4:3 game canvas with no letterbox bars and no
  // stretching, so the window content itself is reshaped to 4:3: measure the
  // XComponent (px) and resize the floating window until the content width is
  // content-height × 4/3. A second pass adjusts the height instead in case the
  // system clamps the requested width.
  private async fitWindowedToGameAspect(): Promise<void> {
    await this.delay(200);
    const win = this.mainWindow;
    if (win === undefined || this.desiredFullscreen) {
      return;
    }
    try {
      if (win.getWindowStatus() !== window.WindowStatusType.FLOATING) {
        return;
      }
      let rect = win.getWindowProperties().windowRect;
      let content = this.getUIContext().getComponentUtils().getRectangleById('SDL_XComponent');
      const contentW = Math.round(content.size.width);
      const contentH = Math.round(content.size.height);
      if (contentW <= 0 || contentH <= 0) {
        return;
      }
      const extraW = Math.max(0, rect.width - contentW);
      const wantW = Math.round(contentH * 4 / 3) + extraW;
      if (Math.abs(wantW - rect.width) > 2) {
        await win.resize(wantW, rect.height);
        hilog.info(DOMAIN, WINDOW_TAG, 'windowed 4:3 fit by width: %{public}dx%{public}d -> %{public}d',
          rect.width, rect.height, wantW);
        await this.delay(200);
      }
      if (this.desiredFullscreen) {
        return;
      }
      rect = win.getWindowProperties().windowRect;
      content = this.getUIContext().getComponentUtils().getRectangleById('SDL_XComponent');
      const fittedW = Math.round(content.size.width);
      const fittedH = Math.round(content.size.height);
      if (fittedW <= 0 || fittedH <= 0 || Math.abs(fittedW * 3 - fittedH * 4) <= 8) {
        return;
      }
      const extraH = Math.max(0, rect.height - fittedH);
      const wantH = Math.round(fittedW * 3 / 4) + extraH;
      if (Math.abs(wantH - rect.height) > 2) {
        await win.resize(rect.width, wantH);
        hilog.info(DOMAIN, WINDOW_TAG, 'windowed 4:3 fit by height: %{public}dx%{public}d -> %{public}d',
          rect.width, rect.height, wantH);
      }
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, WINDOW_TAG, 'windowed 4:3 fit failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
  }

  private delay(ms: number): Promise<void> {
    return new Promise<void>((resolve) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  // ---- game cursor (the SDL OpenHarmony backend has no cursor support) ----

  private pollCursor(): void {
    const request = sdl.consumeCursorRequest();
    if (request !== 0) {
      if (request < 0) {
        this.cursorVisible = false;
      } else {
        this.cursorStyle = this.toPointerStyle(request - 1);
        this.cursorVisible = true;
      }
    }
    if (this.gameHovered) {
      this.applyCursor(false);
    }
  }

  // Maps SDL_SystemCursor (as requested by the game) to an ArkUI PointerStyle.
  private toPointerStyle(systemCursor: number): pointer.PointerStyle {
    switch (systemCursor) {
      case 1:
        return pointer.PointerStyle.TEXT_CURSOR;
      case 2:
        return pointer.PointerStyle.LOADING;
      case 3:
        return pointer.PointerStyle.CURSOR_CROSS;
      case 4:
        return pointer.PointerStyle.RUNNING;
      case 5:
        return pointer.PointerStyle.NORTH_WEST_SOUTH_EAST;
      case 6:
        return pointer.PointerStyle.NORTH_EAST_SOUTH_WEST;
      case 7:
        return pointer.PointerStyle.WEST_EAST;
      case 8:
        return pointer.PointerStyle.NORTH_SOUTH;
      case 9:
        return pointer.PointerStyle.MOVE;
      case 10:
        return pointer.PointerStyle.CURSOR_FORBID;
      case 11:
        return pointer.PointerStyle.HAND_POINTING;
      case 20:
        return pointer.PointerStyle.HELP;
      case 24:
        return pointer.PointerStyle.CURSOR_COPY;
      case 26:
        return pointer.PointerStyle.CURSOR_FORBID;
      case 27:
        return pointer.PointerStyle.HAND_OPEN;
      case 28:
        return pointer.PointerStyle.HAND_GRABBING;
      default:
        return pointer.PointerStyle.DEFAULT;
    }
  }

  private async applyCursor(force: boolean): Promise<void> {
    if (this.windowId < 0) {
      return;
    }
    const wantVisible = this.cursorVisible;
    const wantStyle = this.cursorStyle;
    if (!force && wantVisible === this.appliedVisible &&
      (!wantVisible || wantStyle === this.appliedStyle)) {
      return;
    }
    this.appliedVisible = wantVisible;
    this.appliedStyle = wantStyle;
    try {
      if (!wantVisible) {
        await pointer.setPointerVisible(false);
        return;
      }
      await pointer.setPointerVisible(true);
      await pointer.setPointerStyle(this.windowId, wantStyle);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, CURSOR_TAG, 'apply cursor failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
  }

  // The system title bar (windowed mode) and everything outside the game
  // content keep the normal system pointer.
  private async restoreSystemCursor(): Promise<void> {
    this.appliedVisible = true;
    this.appliedStyle = pointer.PointerStyle.DEFAULT;
    if (this.windowId < 0) {
      return;
    }
    try {
      await pointer.setPointerVisible(true);
      await pointer.setPointerStyle(this.windowId, pointer.PointerStyle.DEFAULT);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(DOMAIN, CURSOR_TAG, 'restore cursor failed: %{public}s',
        err.message !== undefined ? err.message : String(e));
    }
  }

  // ---- save data export/import (the game's 导出存档 / 导入存档 buttons) ----

  private pollSaveTransfer(): void {
    if (this.saveTransferBusy) {
      return;
    }
    const request = sdl.consumeSaveTransferRequest();
    if (request === 1) {
      this.saveTransferBusy = true;
      this.runExportSave().finally(() => {
        this.saveTransferBusy = false;
      });
    } else if (request === 2) {
      this.saveTransferBusy = true;
      this.runImportSave().finally(() => {
        this.saveTransferBusy = false;
      });
    }
  }

  // Same app data folder the native side uses (SDL_GetPrefPath on OHOS).
  private saveUserDataDir(): string {
    return this.filesDir + '/PvZPortable/userdata';
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 3000 });
    } catch (e) {
      hilog.warn(DOMAIN, SAVE_TAG, 'toast failed');
    }
  }

  private reportSaveError(stage: string, e: Object): void {
    const err = e as BusinessError;
    const code = err.code !== undefined ? '[' + err.code + '] ' : '';
    const message = err.message !== undefined ? err.message : String(e);
    hilog.error(DOMAIN, SAVE_TAG, 'save transfer failed (%{public}s): %{public}s%{public}s',
      stage, code, message);
    this.toast('操作失败（' + stage + '）：' + message);
  }

  private saveStamp(): string {
    const d = new Date();
    const mm = d.getMonth() + 1;
    const dd = d.getDate();
    const hh = d.getHours();
    const mi = d.getMinutes();
    return '' + d.getFullYear() + (mm < 10 ? '0' : '') + mm + (dd < 10 ? '0' : '') + dd +
      '_' + (hh < 10 ? '0' : '') + hh + (mi < 10 ? '0' : '') + mi;
  }

  // Packs the game's userdata folder and copies the ZIP to the location the
  // player picks in the system save dialog.
  private async runExportSave(): Promise<void> {
    const srcDir = this.saveUserDataDir();
    if (!this.isDir(srcDir)) {
      this.toast('没有可导出的存档');
      sdl.reportSaveTransferResult(-1);
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      sdl.reportSaveTransferResult(-1);
      return;
    }
    let uris: string[] = [];
    try {
      const options = new picker.DocumentSaveOptions();
      options.newFileNames = ['PvZPortable_Save_' + this.saveStamp() + '.zip'];
      options.fileSuffixChoices = ['压缩包|.zip'];
      const documentPicker = new picker.DocumentViewPicker(context);
      uris = await documentPicker.save(options);
    } catch (e) {
      this.reportSaveError('选择保存位置', e);
      sdl.reportSaveTransferResult(-1);
      return;
    }
    if (uris.length === 0) {
      sdl.reportSaveTransferResult(0);
      return;
    }
    const zipPath = this.cacheDir + '/pvz_save_export.zip';
    try {
      this.removePath(zipPath);
      const options: zlib.Options = {};
      await zlib.compressFile(srcDir, zipPath, options);
      const dst = fileIo.openSync(uris[0],
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        const src = fileIo.openSync(zipPath, fileIo.OpenMode.READ_ONLY);
        try {
          fileIo.copyFileSync(src.fd, dst.fd);
        } finally {
          fileIo.closeSync(src);
        }
      } finally {
        fileIo.closeSync(dst);
      }
      this.toast('存档已导出');
      sdl.reportSaveTransferResult(1);
    } catch (e) {
      this.reportSaveError('导出存档', e);
      sdl.reportSaveTransferResult(-1);
    } finally {
      this.removePath(zipPath);
    }
  }

  // Finds the folder holding users.dat inside the extracted ZIP; exports wrap
  // it in "userdata/", but accept any shallow layout.
  private findSaveUserData(dir: string, depth: number = 0): string {
    if (this.isFile(this.joinPath(dir, 'users.dat'))) {
      return dir;
    }
    if (depth >= 2) {
      return '';
    }
    let names: string[] = [];
    try {
      names = fileIo.listFileSync(dir);
    } catch (e) {
      return '';
    }
    for (const name of names) {
      if (name === 'userdata') {
        const sub = this.joinPath(dir, name);
        if (this.isDir(sub) && this.isFile(this.joinPath(sub, 'users.dat'))) {
          return sub;
        }
      }
    }
    for (const name of names) {
      const sub = this.joinPath(dir, name);
      if (this.isDir(sub)) {
        const found = this.findSaveUserData(sub, depth + 1);
        if (found.length > 0) {
          return found;
        }
      }
    }
    return '';
  }

  // Replaces the game's userdata folder with the one from the chosen ZIP; the
  // game reloads its profiles when it polls result 2.
  private async runImportSave(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      sdl.reportSaveTransferResult(-1);
      return;
    }
    let uris: string[] = [];
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['压缩包|.zip,.ZIP'];
      options.defaultFilePathUri = PICKER_START_URI;
      const documentPicker = new picker.DocumentViewPicker(context);
      uris = await documentPicker.select(options);
    } catch (e) {
      this.reportSaveError('选择压缩包', e);
      sdl.reportSaveTransferResult(-1);
      return;
    }
    if (uris.length === 0) {
      sdl.reportSaveTransferResult(0);
      return;
    }
    const zipPath = this.cacheDir + '/pvz_save_import.zip';
    const extractDir = this.cacheDir + '/pvz_save_import';
    const tmpDir = this.filesDir + '/PvZPortable/userdata.import';
    const oldDir = this.filesDir + '/PvZPortable/userdata.old';
    try {
      this.removePath(zipPath);
      this.removePath(extractDir);
      this.copyGrantedFile(uris[0], '', zipPath);
      fileIo.mkdirSync(extractDir, true);
      await zlib.decompressFile(zipPath, extractDir);
      const root = this.findSaveUserData(extractDir);
      if (root.length === 0) {
        throw new Error('压缩包内未找到存档（users.dat）');
      }
      this.removePath(tmpDir);
      this.copySandboxTree(root, tmpDir);
      this.swapUserData(tmpDir, oldDir);
      this.toast('存档已导入');
      sdl.reportSaveTransferResult(2);
    } catch (e) {
      this.reportSaveError('导入存档', e);
      sdl.reportSaveTransferResult(-1);
    } finally {
      this.removePath(zipPath);
      this.removePath(extractDir);
      this.removePath(tmpDir);
    }
  }

  private swapUserData(tmpDir: string, oldDir: string): void {
    const userData = this.saveUserDataDir();
    this.removePath(oldDir);
    let movedOld = false;
    try {
      if (this.exists(userData)) {
        fileIo.renameSync(userData, oldDir);
        movedOld = true;
      }
      fileIo.renameSync(tmpDir, userData);
    } catch (e) {
      if (movedOld && !this.exists(userData)) {
        try {
          fileIo.renameSync(oldDir, userData);
        } catch (e2) {
          hilog.error(DOMAIN, SAVE_TAG, 'failed to restore userdata');
        }
      }
      const err = e as BusinessError;
      throw new Error(err.message !== undefined ? err.message : String(e));
    }
    this.removePath(oldDir);
  }

  private resDir(): string {
    return this.filesDir + '/pvz/res';
  }

  private exists(path: string): boolean {
    try {
      return fileIo.accessSync(path);
    } catch (e) {
      return false;
    }
  }

  private isDir(target: string): boolean {
    try {
      return fileIo.statSync(target).isDirectory();
    } catch (e) {
      return false;
    }
  }

  private isFile(target: string): boolean {
    try {
      return fileIo.statSync(target).isFile();
    } catch (e) {
      return false;
    }
  }

  private joinPath(folder: string, name: string): string {
    return folder.endsWith('/') ? folder + name : folder + '/' + name;
  }

  private removePath(path: string): void {
    if (!this.exists(path)) {
      return;
    }
    try {
      if (this.isDir(path)) {
        fileIo.rmdirSync(path);
      } else {
        fileIo.unlinkSync(path);
      }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'failed to remove %{public}s', path);
    }
  }

  private hasAssets(): boolean {
    return this.filesDir.length > 0 && this.exists(this.resDir() + '/main.pak') &&
      this.isDir(this.resDir() + '/properties');
  }

  private resetRes(): string {
    const res = this.resDir();
    this.removePath(res);
    fileIo.mkdirSync(res, true);
    return res;
  }

  private reportError(stage: string, e: Object): void {
    const err = e as BusinessError;
    const code = err.code !== undefined ? '[' + err.code + '] ' : '';
    const message = err.message !== undefined ? err.message : String(e);
    hilog.error(DOMAIN, TAG, 'import failed (%{public}s): %{public}s%{public}s', stage, code, message);
    this.status = '导入失败（' + stage + '）：' + code + message;
  }

  // ---- sandbox-only helpers (ZIP staging / install) ----

  // The destination of copyFileSync must be a plain path.
  private copySandboxFile(src: string, dst: string): void {
    const srcFile = fileIo.openSync(src, fileIo.OpenMode.READ_ONLY);
    try {
      fileIo.copyFileSync(srcFile.fd, dst);
    } finally {
      fileIo.closeSync(srcFile);
    }
  }

  private copySandboxTree(src: string, dst: string): void {
    fileIo.mkdirSync(dst, true);
    const names: string[] = fileIo.listFileSync(src);
    for (const name of names) {
      const srcPath = this.joinPath(src, name);
      const dstPath = this.joinPath(dst, name);
      if (this.isDir(srcPath)) {
        this.copySandboxTree(srcPath, dstPath);
      } else {
        this.copySandboxFile(srcPath, dstPath);
      }
    }
  }

  private isResRoot(dir: string): boolean {
    return this.exists(this.joinPath(dir, 'main.pak')) && this.isDir(this.joinPath(dir, 'properties'));
  }

  private findPackageRoot(dir: string, depth: number = 0): string {
    if (this.isResRoot(dir)) {
      return dir;
    }
    if (depth >= 1) {
      return '';
    }
    let names: string[] = [];
    try {
      names = fileIo.listFileSync(dir);
    } catch (e) {
      return '';
    }
    for (const name of names) {
      const sub = this.joinPath(dir, name);
      if (this.isDir(sub)) {
        const found = this.findPackageRoot(sub, depth + 1);
        if (found.length > 0) {
          return found;
        }
      }
    }
    return '';
  }

  private installFrom(root: string): void {
    const res = this.resetRes();
    this.copySandboxFile(this.joinPath(root, 'main.pak'), this.joinPath(res, 'main.pak'));
    this.copySandboxTree(this.joinPath(root, 'properties'), this.joinPath(res, 'properties'));
  }

  // ---- document-picker helpers (folder URIs) ----

  // listFileSync only understands the plain path portion of a picker folder URI.
  private folderPathOf(folderUri: string): string {
    try {
      return new fileUri.FileUri(folderUri).path;
    } catch (e) {
      return '';
    }
  }

  private listNames(folder: string): string[] {
    const options: ListFileOptions = { recursion: false };
    return fileIo.listFileSync(folder, options);
  }

  // The URI path is percent-encoded when the folder name is not ASCII; probe
  // both forms and keep whichever the fs layer can list.
  private listableFolderPath(path: string): string {
    const candidates: string[] = [];
    if (path.length > 0) {
      candidates.push(path);
      try {
        const decoded = decodeURIComponent(path);
        if (decoded !== path) {
          candidates.push(decoded);
        }
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'failed to decode folder path');
      }
    }
    for (const candidate of candidates) {
      try {
        this.listNames(candidate);
        return candidate;
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'cannot list folder path');
      }
    }
    return path;
  }

  private listFolder(uri: string, path: string): string[] {
    let firstError: Error | undefined = undefined;
    if (path.length > 0) {
      try {
        return this.listNames(path);
      } catch (e) {
        firstError = e as Error;
      }
    }
    try {
      return this.listNames(uri);
    } catch (e) {
      throw firstError !== undefined ? firstError : (e as Error);
    }
  }

  // Reads through the granted child URI first; the plain path is the fallback.
  private copyGrantedFile(srcUri: string, srcPath: string, dst: string): void {
    let src: fileIo.File | undefined = undefined;
    let firstError: Error | undefined = undefined;
    if (srcUri.startsWith('file://')) {
      try {
        src = fileIo.openSync(srcUri, fileIo.OpenMode.READ_ONLY);
      } catch (e) {
        firstError = e as Error;
      }
    }
    if (src === undefined && srcPath.length > 0) {
      try {
        src = fileIo.openSync(srcPath, fileIo.OpenMode.READ_ONLY);
      } catch (e) {
        if (firstError === undefined) {
          firstError = e as Error;
        }
      }
    }
    if (src === undefined) {
      throw firstError !== undefined ? firstError : new Error('无法读取 ' + srcUri);
    }
    try {
      fileIo.copyFileSync(src.fd, dst);
    } finally {
      fileIo.closeSync(src);
    }
  }

  private copyGrantedTree(uriDir: string, pathDir: string, dstDir: string): void {
    fileIo.mkdirSync(dstDir, true);
    const names: string[] = this.listFolder(uriDir, pathDir);
    for (const name of names) {
      if (name.length === 0 || name.startsWith('.')) {
        continue;
      }
      const srcUri = this.joinPath(uriDir, name);
      const srcPath = pathDir.length > 0 ? this.joinPath(pathDir, name) : '';
      const base = srcPath.length > 0 ? srcPath : srcUri;
      const dst = this.joinPath(dstDir, name);
      if (this.isDir(base)) {
        this.copyGrantedTree(srcUri, srcPath, dst);
      } else {
        this.copyGrantedFile(srcUri, srcPath, dst);
      }
    }
  }

  private isFolderRoot(uri: string, path: string): boolean {
    const base = path.length > 0 ? path : uri;
    return this.isFile(this.joinPath(base, 'main.pak')) && this.isDir(this.joinPath(base, 'properties'));
  }

  private findFolderRoot(uri: string, path: string, depth: number = 0): string[] {
    if (this.isFolderRoot(uri, path)) {
      return [uri, path];
    }
    if (depth >= 2) {
      return [];
    }
    let names: string[] = [];
    try {
      names = this.listFolder(uri, path);
    } catch (e) {
      return [];
    }
    for (const name of names) {
      if (name.length === 0 || name.startsWith('.')) {
        continue;
      }
      const subUri = this.joinPath(uri, name);
      const subPath = path.length > 0 ? this.joinPath(path, name) : '';
      const base = subPath.length > 0 ? subPath : subUri;
      if (this.isDir(base)) {
        const found = this.findFolderRoot(subUri, subPath, depth + 1);
        if (found.length > 0) {
          return found;
        }
      }
    }
    return [];
  }

  // ---- import flows ----

  private async importZip(uri: string): Promise<void> {
    if (this.cacheDir.length === 0) {
      return;
    }
    const zipPath = this.cacheDir + '/pvz_import.zip';
    const extractDir = this.cacheDir + '/pvz_import';
    this.busy = true;
    let stage = '读取压缩包';
    try {
      this.status = '正在读取压缩包…';
      this.removePath(zipPath);
      this.removePath(extractDir);
      this.copyGrantedFile(uri, '', zipPath);
      fileIo.mkdirSync(extractDir, true);
      stage = '解压';
      this.status = '正在解压…';
      await zlib.decompressFile(zipPath, extractDir);
      stage = '查找游戏资源';
      this.status = '正在查找游戏资源…';
      const root = this.findPackageRoot(extractDir);
      if (root.length === 0) {
        throw new Error('压缩包内未找到 main.pak 与 properties/');
      }
      stage = '复制游戏资源';
      this.status = '正在复制游戏资源…';
      this.installFrom(root);
      this.status = '';
    } catch (e) {
      this.reportError(stage, e);
    } finally {
      this.removePath(zipPath);
      this.removePath(extractDir);
      this.busy = false;
      this.ready = this.hasAssets();
    }
  }

  private async importFolder(uri: string): Promise<void> {
    this.busy = true;
    let stage = '读取所选文件夹';
    try {
      this.status = '正在读取所选文件夹…';
      const folderPath = this.listableFolderPath(this.folderPathOf(uri));
      stage = '查找游戏资源';
      this.status = '正在查找游戏资源…';
      const root = this.findFolderRoot(uri, folderPath);
      if (root.length === 0) {
        throw new Error('所选文件夹内未找到 main.pak 与 properties/');
      }
      const rootUri = root[0];
      const rootPath = root[1];
      stage = '复制游戏资源';
      this.status = '正在复制游戏资源…';
      const res = this.resetRes();
      this.copyGrantedFile(this.joinPath(rootUri, 'main.pak'),
        rootPath.length > 0 ? this.joinPath(rootPath, 'main.pak') : '',
        this.joinPath(res, 'main.pak'));
      this.copyGrantedTree(this.joinPath(rootUri, 'properties'),
        rootPath.length > 0 ? this.joinPath(rootPath, 'properties') : '',
        this.joinPath(res, 'properties'));
      this.status = '';
    } catch (e) {
      this.reportError(stage, e);
    } finally {
      this.busy = false;
      this.ready = this.hasAssets();
    }
  }

  private async pickZip(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['压缩包|.zip,.ZIP'];
      const documentPicker = new picker.DocumentViewPicker(context);
      const uris = await documentPicker.select(options);
      if (uris.length > 0) {
        await this.importZip(uris[0]);
      }
    } catch (e) {
      this.reportError('选择压缩包', e);
    }
  }

  private async pickFolder(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.selectMode = picker.DocumentSelectMode.FOLDER;
      options.defaultFilePathUri = PICKER_START_URI;
      const documentPicker = new picker.DocumentViewPicker(context);
      const uris = await documentPicker.select(options);
      if (uris.length > 0) {
        await this.importFolder(uris[0]);
      }
    } catch (e) {
      this.reportError('选择文件夹', e);
    }
  }

  @Builder
  private ImportView() {
    Column() {
      Text('PvZ PortableH')
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor('#4C8C2B')
      Text('首次运行需要导入游戏资源')
        .fontSize(18)
        .fontColor('#1565C0')
        .margin({ top: 24 })
      Text('请从合法购买的《植物大战僵尸：年度版》中准备 main.pak 与 properties/：' +
        '可打包为 ZIP 压缩包导入，也可直接选择它们所在的文件夹（复制到应用私有目录）。')
        .fontSize(14)
        .fontColor('#808080')
        .textAlign(TextAlign.Center)
        .margin({ top: 12 })
        .padding({ left: 24, right: 24 })
      Button('导入 ZIP 压缩包')
        .width(260)
        .height(44)
        .margin({ top: 36 })
        .enabled(!this.busy)
        .onClick(() => {
          this.pickZip();
        })
      Button('导入文件夹')
        .width(260)
        .height(44)
        .margin({ top: 12 })
        .enabled(!this.busy)
        .onClick(() => {
          this.pickFolder();
        })
      if (this.busy) {
        LoadingProgress()
          .width(36)
          .height(36)
          .margin({ top: 24 })
      }
      if (this.status.length > 0) {
        Text(this.status)
          .fontSize(13)
          .fontColor('#C03030')
          .textAlign(TextAlign.Center)
          .margin({ top: 16 })
          .padding({ left: 24, right: 24 })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#F5F5F0')
  }

  build() {
    Stack() {
      if (this.ready) {
        if (this.windowReady) {
          XComponent({ id: 'SDL_XComponent', type: XComponentType.SURFACE, libraryname: 'SDL3' })
            .id('SDL_XComponent')
            .width('100%')
            .height('100%')
            .onHover((isHover: boolean) => {
              this.gameHovered = isHover;
              if (isHover) {
                this.applyCursor(true);
              } else {
                this.restoreSystemCursor();
              }
            })
        }
      } else {
        this.ImportView()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
    .keyboardShortcut(FunctionKey.ESC, [], () => {
      this.onEscapeShortcut();
    })
  }
}