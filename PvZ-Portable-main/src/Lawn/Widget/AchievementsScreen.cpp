/*
 * Copyright (C) 2026 Zhou Qiankang <wszqkzqk@qq.com>
 *
 * SPDX-License-Identifier: LGPL-3.0-or-later
 *
 * This file is part of PvZ-Portable.
 *
 * PvZ-Portable is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PvZ-Portable is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with PvZ-Portable. If not, see <https://www.gnu.org/licenses/>.
 */

#include "AchievementsScreen.h"
#include "../Board.h"
#include "GameButton.h"
#include "GameSelector.h"
#include "../../LawnApp.h"
#include "AlmanacDialog.h"
#include "../../Resources.h"
#include "../System/Music.h"
#include "../../GameConstants.h"
#include "../System/PlayerInfo.h"
#include "../System/ProfileMgr.h"
#include "../../PvzpLib/PvzpFoley.h"
#include "../../PvzpLib/PvzpDebug.h"
#include "../../PvzpLib/PvzpCommon.h"
#include "graphics/Font.h"
#include "../../PvzpLib/Reanimator.h"
#include "../../PvzpLib/PvzpParticle.h"
#include "widget/Dialog.h"
#include "widget/WidgetManager.h"

Rect aBackButtonRect = { 120, 35, 130, 80 };

constinit const AchievementItem gAchievementList[MAX_ACHIEVEMENTS] = {
	{ "ACHIEVEMENT_HOME_SECURITY_TITLE", "Home Lawn Security", "ACHIEVEMENT_HOME_SECURITY_DESCRIPTION", "Complete Adventure Mode." },
	{ "ACHIEVEMENT_NOBEL_PEAS_PRIZE_TITLE", "Nobel Peas Prize", "ACHIEVEMENT_NOBEL_PEAS_PRIZE_DESCRIPTION", "Get the golden sunflower trophy." },
	{ "ACHIEVEMENT_BETTER_OFF_DEAD_TITLE", "Better Off Dead", "ACHIEVEMENT_BETTER_OFF_DEAD_DESCRIPTION", "Get to a streak of 10 in I, Zombie Endless" },
	{ "ACHIEVEMENT_CHINA_SHOP_TITLE", "China Shop", "ACHIEVEMENT_CHINA_SHOP_DESCRIPTION", "Get to a streak of 15 in Vasebreaker Endless" },
	{ "ACHIEVEMENT_SPUDOW_TITLE", "SPUDOW!", "ACHIEVEMENT_SPUDOW_DESCRIPTION", "Blow up a zombie using a Potato Mine." },
	{ "ACHIEVEMENT_EXPLODONATOR_TITLE", "Explodonator", "ACHIEVEMENT_EXPLODONATOR_DESCRIPTION", "Take out 10 full-sized zombies with a single Cherry Bomb." },
	{ "ACHIEVEMENT_MORTICULTURALIST_TITLE", "Morticulturalist", "ACHIEVEMENT_MORTICULTURALIST_DESCRIPTION", "Collect all 49 plants (including plants from Crazy Dave's shop)." },
	{ "ACHIEVEMENT_DONT_PEA_IN_POOL_TITLE", "Don't Pea in the Pool", "ACHIEVEMENT_DONT_PEA_IN_POOL_DESCRIPTION", "Complete a daytime pool level without using pea shooters of any kind." },
	{ "ACHIEVEMENT_ROLL_SOME_HEADS_TITLE", "Roll Some Heads", "ACHIEVEMENT_ROLL_SOME_HEADS_DESCRIPTION", "Bowl over 5 zombies with a single Wall-Nut." },
	{ "ACHIEVEMENT_GROUNDED_TITLE", "Grounded", "ACHIEVEMENT_GROUNDED_DESCRIPTION", "Defeat a normal roof level without using any catapult plants." },
	{ "ACHIEVEMENT_ZOMBOLOGIST_TITLE", "Zombologist", "ACHIEVEMENT_ZOMBOLOGIST_DESCRIPTION", "Discover the Yeti zombie." },
	{ "ACHIEVEMENT_PENNY_PINCHER_TITLE", "Penny Pincher", "ACHIEVEMENT_PENNY_PINCHER_DESCRIPTION", "Pick up 30 coins in a row on a single level without letting any disappear." },
	{ "ACHIEVEMENT_SUNNY_DAYS_TITLE", "Sunny Days", "ACHIEVEMENT_SUNNY_DAYS_DESCRIPTION", "Get 8000 sun during a single level." },
	{ "ACHIEVEMENT_POPCORN_PARTY_TITLE", "Popcorn Party", "ACHIEVEMENT_POPCORN_PARTY_DESCRIPTION", "Defeat 2 Gargantuars with Corn Cob missiles in a single level." },
	{ "ACHIEVEMENT_GOOD_MORNING_TITLE", "Good Morning", "ACHIEVEMENT_GOOD_MORNING_DESCRIPTION", "Complete a daytime level by planting only Mushrooms and Coffee Beans." },
	{ "ACHIEVEMENT_NO_FUNGUS_AMONG_US_TITLE", "No Fungus Among Us", "ACHIEVEMENT_NO_FUNGUS_AMONG_US_DESCRIPTION", "Complete a nighttime level without planting any Mushrooms." },
	{ "ACHIEVEMENT_BEYOND_THE_GRAVE_TITLE", "Beyond the Grave", "ACHIEVEMENT_BEYOND_THE_GRAVE_DESCRIPTION", "Beat all 20 mini games." },
	{ "ACHIEVEMENT_IMMORTAL_TITLE", "Immortal", "ACHIEVEMENT_IMMORTAL_DESCRIPTION", "Survive 20 waves of pure zombie ferocity." },
	{ "ACHIEVEMENT_TOWERING_WISDOM_TITLE", "Towering Wisdom", "ACHIEVEMENT_TOWERING_WISDOM_DESCRIPTION", "Grow the Tree of Wisdom to 100 feet." },
	{ "ACHIEVEMENT_MUSTACHE_MODE_TITLE", "Mustache Mode", "ACHIEVEMENT_MUSTACHE_MODE_DESCRIPTION", "Enable Mustache Mode" }
};

AchievementsWidget::AchievementsWidget(LawnApp* theApp) {
	mApp = theApp;
	mWidth = 800;
	mHeight = IMAGE_ACHEESEMENTS_CHINA->mHeight + IMAGE_SELECTORSCREEN_ACHIEVEMENTS_BG->mHeight + 15700;
	mScrollDirection = -1;
	mScrollValue = 0;
	mDefaultScrollValue = 30;
	mScrollDecay = 1;
	mDidPressMoreButton = false;
	mMoreRockRect = Rect(710, 470, IMAGE_ACHEESEMENTS_MORE_ROCK->mWidth - 25, IMAGE_ACHEESEMENTS_MORE_ROCK->mHeight - 50);
}

AchievementsWidget::~AchievementsWidget() {

}

void AchievementsWidget::Update() {
	MarkDirty();
	if (mScrollValue <= 0)
		return;

	mScrollValue = std::min(mScrollValue, mDefaultScrollValue);

	mScrollValue -= mScrollDecay;

	int aNewY = mY + mScrollValue * mScrollDirection;
	aNewY = std::min(aNewY, -1);
	//if (aNewY >= mApp->mHeight)
	//	aNewY = mApp->mHeight;

	int aMaxScroll = 2 * mApp->mHeight + 50 - mHeight;
	aNewY = std::max(aNewY, aMaxScroll);

	mY = aNewY;

	int aDelta = aNewY - mY;
	mMoreRockRect.mY += aDelta;
	aBackButtonRect.mY += aDelta;

	mScrollValue = std::max(mScrollValue, 0);
}

void AchievementsWidget::Draw(Graphics* g) {
	g->DrawImage(IMAGE_SELECTORSCREEN_ACHIEVEMENTS_BG, 0, 0);

	int aHeight = IMAGE_SELECTORSCREEN_ACHIEVEMENTS_BG->mHeight;
	for (int i = 1; i <= 70; i++)
		g->DrawImage(IMAGE_ACHEESEMENTS_HOLE_TILE, 0, aHeight * i);

	g->DrawImage(IMAGE_ACHEESEMENTS_BOOKWORM, 0, 1125);
	g->DrawImage(IMAGE_ACHEESEMENTS_BEJEWELED, 0, 2250);
	g->DrawImage(IMAGE_ACHEESEMENTS_CHUZZLE, 0, 4500);
	g->DrawImage(IMAGE_ACHEESEMENTS_PEGGLE, 0, 6750);
	g->DrawImage(IMAGE_ACHEESEMENTS_PIPE, 0, 9000);
	g->DrawImage(IMAGE_ACHEESEMENTS_ZUMA, 0, 11250);

	g->DrawImage(IMAGE_ACHEESEMENTS_CHINA, 0, mHeight - IMAGE_ACHEESEMENTS_CHINA->mHeight - /*50*/ 650);

	if (aBackButtonRect.Contains(mWidgetManager->mLastMouseX - mX, mWidgetManager->mLastMouseY - mY))
		g->DrawImage(IMAGE_ACHEESEMENTS_BACK_HIGHLIGHT, 128, 55);

	// The Chinese descriptions keep the manual breaks authored for the English
	// text; at the 15 px ascent their explicit lines exceed the 212 px column
	// and wrap into extra lines that run into the next row's title. One pixel
	// smaller keeps each explicit line inside the column.
	FONT_DWARVENTODCRAFT12->SetSystemGlyphRasterOverride(14, -1);

	for (int i = 0; i < MAX_ACHIEVEMENTS; i++) {
		bool aHasAchievement;
		if (mApp->mPlayerInfo) aHasAchievement = mApp->mPlayerInfo->mEarnedAchievements[i];
		else aHasAchievement = false;

		int aCurrAchievementOff = 57 * int(i / 2);
		int aImageXPos = i % 2 == 0 ? 120 : 410;
		int aImageYPos = 178 + aCurrAchievementOff;
		int aTextXPos = aImageXPos + 70;
		int aTextYPos = aImageYPos + 16;

		// Achievement images
		Rect aSrcRect(70 * (i % 7), 70 * (i / 7), 70, 70);
		Rect aDestRect(aImageXPos, aImageYPos, 56, 56);

		g->SetColorizeImages(true);
		g->SetColor(aHasAchievement ? Color(255, 255, 255) : Color(255, 255, 255, 32));

		g->DrawImage(IMAGE_ACHEESEMENTS_ICONS, aDestRect, aSrcRect);
		g->SetColorizeImages(false);

		// Achievement titles
		g->SetFont(FONT_DWARVENTODCRAFT15);
		g->SetColor(Color(21, 175, 0));

		std::string aName = mApp->GetString(gAchievementList[i].titleKey, gAchievementList[i].titleFallback);
		g->DrawString(aName, aTextXPos, aTextYPos);

		// Achievement descriptions
		Rect aPos = Rect(aTextXPos, aTextYPos + 6, 212, 60);

		g->SetFont(FONT_DWARVENTODCRAFT12);
		g->SetColor(Color(255, 255, 255));

		std::string aDesc = mApp->GetString(gAchievementList[i].descriptionKey, gAchievementList[i].descriptionFallback);
		g->WriteWordWrapped(aPos, aDesc, 15);
	}

	FONT_DWARVENTODCRAFT12->SetSystemGlyphRasterOverride(0, -1);

	g->DrawImage(IMAGE_ACHEESEMENTS_MORE_ROCK, 700, 450);

	bool aIsHighlight = mMoreRockRect.Contains(mWidgetManager->mLastMouseX - mX, mWidgetManager->mLastMouseY - mY);
	if (mDidPressMoreButton) {
		g->DrawImage(aIsHighlight ? IMAGE_ACHEESEMENTS_TOP_BUTTON_HIGHLIGHT : IMAGE_ACHEESEMENTS_TOP_BUTTON, 700, 450);
	}
	else {
		g->DrawImage(aIsHighlight ? IMAGE_ACHEESEMENTS_MORE_BUTTON_HIGHLIGHT : IMAGE_ACHEESEMENTS_MORE_BUTTON, 700, 450);
	}
}

void AchievementsWidget::KeyDown(KeyCode theKey) {
	if (theKey == KEYCODE_UP) {
		mScrollValue = mDefaultScrollValue;
		mScrollDirection = 1;
	}
	else if (theKey == KEYCODE_DOWN) {
		mScrollValue = mDefaultScrollValue;
		mScrollDirection = -1;
	}
	else if (theKey == KEYCODE_ESCAPE) {
		mApp->mGameSelector->SlideTo(0, 0);
		mApp->mGameSelector->mWidgetManager->SetFocus(mApp->mGameSelector.get());
	}
}

void AchievementsWidget::MouseDown(int x, int y, [[maybe_unused]] int theClickCount) {
	if (aBackButtonRect.Contains(x, y))
		mApp->PlaySample(SOUND_GRAVEBUTTON);

	if (mMoreRockRect.Contains(x, y))
		mApp->PlaySample(SOUND_GRAVEBUTTON);
}

void AchievementsWidget::MouseUp(int x, int y, [[maybe_unused]] int theClickCount) {
	Point aPos = Point(x, y);
	if (aBackButtonRect.Contains(aPos)) {
		mApp->mGameSelector->SlideTo(0, 0);
		mApp->mGameSelector->mWidgetManager->SetFocus(mApp->mGameSelector.get());
	}

	if (mMoreRockRect.Contains(aPos)) {
		mDidPressMoreButton = !mDidPressMoreButton;
		mScrollDirection = mDidPressMoreButton ? -1 : 1;
		mScrollValue = 20;
	}
}

void AchievementsWidget::MouseWheel(int theDelta) {
	mScrollValue = mDefaultScrollValue;

	if (theDelta > 0)
		mScrollDirection = 1;
	else if (theDelta < 0)
		mScrollDirection = -1;
}

void ReportAchievement::GiveAchievement(LawnApp* theApp, int theAchievement, bool theForceGive) {
	if (!theApp->mPlayerInfo)
		return;

	if (theApp->mPlayerInfo->mEarnedAchievements[theAchievement])
		return;

	theApp->mPlayerInfo->mEarnedAchievements[theAchievement] = true;

	if (!theForceGive)
		return;

	std::string aAchievementName = theApp->GetString(gAchievementList[theAchievement].titleKey, gAchievementList[theAchievement].titleFallback);
	std::string aMessage = PvzpReplaceString(
		theApp->GetString("ACHIEVEMENT_ACHIEVED", "{ACHIEVEMENT} Achievement!"),
		"{ACHIEVEMENT}",
		aAchievementName
	);

	if (theApp->mBoard) {
		theApp->mBoard->DisplayAdvice(aMessage, MESSAGE_STYLE_ACHIEVEMENT, AdviceType::ADVICE_NONE);
		theApp->mPlayerInfo->mShownAchievements[theAchievement] = true;
		theApp->PlaySample(SOUND_ACHIEVEMENT);
	}
}

void ReportAchievement::AchievementInitForPlayer(LawnApp* theApp) {
	if (!theApp || !theApp->mPlayerInfo)
		return;
	// @windowslover1234, for whatever reason, these three checks cause crashes on Windows, but not Linux.
	if (theApp->HasFinishedAdventure()) {
		GiveAchievement(theApp, AchievementId::HomeSecurity, true);
	}

	if (theApp->EarnedGoldTrophy()) {
		GiveAchievement(theApp, AchievementId::NovelPeasPrize, true);
	}

	if (theApp->CanSpawnYetis()) {
		GiveAchievement(theApp, AchievementId::Zombologist, true);
	}

	int aTreeSize = theApp->mPlayerInfo->mChallengeRecords[GAMEMODE_TREE_OF_WISDOM - GAMEMODE_SURVIVAL_NORMAL_STAGE_1];
	if (aTreeSize >= 100) {
		GiveAchievement(theApp, AchievementId::ToweringWisdom, true);
	}

	bool aGiveAchievement = true;
	for (int aSeedType = SeedType::SEED_GATLINGPEA; aSeedType <= SeedType::SEED_IMITATER; aSeedType++) {
		if (!theApp->HasSeedType(SeedType(aSeedType)))
			aGiveAchievement = false;
	}

	if (aGiveAchievement) {
		GiveAchievement(theApp, AchievementId::Morticulturalist, aGiveAchievement);
	}
}
