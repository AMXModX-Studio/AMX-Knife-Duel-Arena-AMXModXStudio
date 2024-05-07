#include <amxmodx>
#include <reapi>

#define PLUGIN "[ReAPI] Knife Duel Menu"
#define VERSION "0.1"
#define AUTHOR "NightMira"

#define DUEL_TASK 123
#define SETTINGS_ACCESS ADMIN_RCON

native knife_arena_get(Arenas_Default);
native knife_arena_size();
native knife_settings_open(iPlayer);
native knife_user_lose(iPlayer, iType);

new const MENU_DUEL_ID[] = "Show_MainMenu";
new const MENU_PLAYER_ID[] = "Show_PlayerMenu";
new const PLAYERS_PER_PAGE = 8
new const MENU_SURRENGE_ID[] = "Show_SurrengeMenu";

//new g_iSyncDuelInformer;
enum _: eTypeDuel {
	t1HP = 0,
	t35HP,
	tNONSTOP,
	tONLYLEFTHIT
};
enum _: eScore {
	ArenaNumber,
	Kill1,
	Kill2
};
enum _: ePlayer {
	Kill,
	LastNick[MAX_NAME_LENGTH],
	bool:ActiveDuel,
	bool:Display,
	ArenaNumber,
	Type,
	Win,
	Lose
};
new g_aPlayer[MAX_PLAYERS + 1][ePlayer];

new g_iTargetPlayer[MAX_PLAYERS + 1], g_iMenuPlayers[MAX_PLAYERS + 1][MAX_PLAYERS + 1],g_iMenuPage[MAX_PLAYERS + 1], g_iMaxPlayers;

public plugin_init() {
	register_plugin(PLUGIN, VERSION, AUTHOR);
	new const cmds[][] = {
		"duel", "say /duel", "say_team /duel"
	};
	for(new i = 0; i < sizeof(cmds); i++) {
		register_clcmd(cmds[i], "@Command_Menu");
	}

	register_menucmd(register_menuid(MENU_DUEL_ID), 1024, "Handle_MainMenu");
	register_menucmd(register_menuid(MENU_SURRENGE_ID), 1024, "Handle_SurrengeMenu");
	register_menucmd(register_menuid(MENU_PLAYER_ID), 1024, "Handle_PlayerMenu");
}

public @Command_Menu(iPlayer) {
	if(g_aPlayer[iPlayer][ActiveDuel]) {
		return Show_SurrengeMenu(iPlayer);
	}
	else return Show_MainMenu(iPlayer);
}

public client_putinserver(iPlayer) {
	g_aPlayer[iPlayer][LastNick] = "";
	g_aPlayer[iPlayer][ActiveDuel] = false;
	g_aPlayer[iPlayer][Display] = false;
	g_aPlayer[iPlayer][ArenaNumber] = knife_arena_get(0);
	g_aPlayer[iPlayer][Type] = t1HP;
	g_aPlayer[iPlayer][Win] = 0;
	g_aPlayer[iPlayer][Lose] = 0;
}

Show_MainMenu(iPlayer) {
	new iWin, iLose, 
		iDuel, sLastDuelName[32], 
		bDisplay, iFlags, 
		iPlace, iType, 
		iTargetPlayer;

	@GetData(iPlayer, iWin, iLose, iDuel, bDisplay, iPlace, iType, iTargetPlayer);
	format(sLastDuelName, charsmax(sLastDuelName), g_aPlayer[iPlayer][LastNick]);
	iFlags = get_user_flags(iPlayer);

	new szMenu[512], iKeys = (1<<0|1<<1|1<<2|1<<4|1<<9),
	iLen = formatex(szMenu, charsmax(szMenu), "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TITLE", iDuel, iWin, iLose);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TARGET", 1);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_PLACE", 2);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TYPE", 3);

	if(iTargetPlayer) {
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_START_DUEL");
		iKeys |= (1<<3);
	}
	else iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_START_DUEL");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_LAST", 4, sLastDuelName);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_DISPLAY", 5, iPlayer, bDisplay ? "KNIFE_YES" : "KNIFE_NO");

	if(iFlags & SETTINGS_ACCESS) {
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_SETTINGS", 5);
		iKeys |= (1<<6);
	}
	else iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_SETTINGS", 5);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TOP", 6);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TEAM", 7);

	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n%l", iPlayer, "KNIFE_EXIT", 0);

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_DUEL_ID);
}

public Handle_MainMenu(iPlayer, iKey) {
	switch(iKey) {
		case 0: {
			return Show_PlayerMenu(iPlayer, g_iMenuPage[iPlayer] = 0);
		}
		case 1: {
			if(g_aPlayer[iPlayer][ArenaNumber] >= knife_arena_size()) {
				g_aPlayer[iPlayer][ArenaNumber] = 0;
			}
			else 
				g_aPlayer[iPlayer][ArenaNumber]++;
			return Show_MainMenu(iPlayer);
		}
		case 2: {
			if(g_aPlayer[iPlayer][Type] == tONLYLEFTHIT) {
				g_aPlayer[iPlayer][Type] = t1HP;
			}
			else g_aPlayer[iPlayer][Type]++;
			return Show_MainMenu(iPlayer);
		}
		case 3: {
			@StartDuel(iPlayer);
			return Show_MainMenu(iPlayer);
		}
		case 5: {
			g_aPlayer[iPlayer][Display] = !g_aPlayer[iPlayer][Display];
			return Show_MainMenu(iPlayer);
		}
		case 6: {
			knife_settings_open(iPlayer);
		}
	}
	return PLUGIN_HANDLED;
}

Show_SurrengeMenu(iPlayer) {
	new szMenu[512], iKeys = (1<<0|1<<1|1<<9),
	iLen = formatex(szMenu, charsmax(szMenu), "%l^n^n", iPlayer, "KNIFE_MENU_SURRENGE_TITLE");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_NO", 1);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_YES", 2);

	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n%l", iPlayer, "KNIFE_EXIT", 0);

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_SURRENGE_ID);
}

public Handle_SurrengeMenu(iPlayer, iKey) {
	switch(iKey) {
		case 1: {
			knife_user_lose(iPlayer, .iType = 1); // 1 - Сдался, 0 - Проиграл
			Show_MainMenu(g_iTargetPlayer[iPlayer]);
			return Show_MainMenu(iPlayer);
		}
	}
	return PLUGIN_HANDLED;
}

Show_PlayerMenu(iPlayer, iPos) {
	if(iPos < 0) 
		return Show_MainMenu(iPlayer);
	new iPlayersNum;
	for(new i = 1; i <= g_iMaxPlayers; i++)
	{
		if(i == iPlayer) continue;
		g_iMenuPlayers[id][iPlayersNum++] = i;
	}
	new iStart = iPos * PLAYERS_PER_PAGE;
	if(iStart > iPlayersNum) iStart = iPlayersNum;
	iStart = iStart - (iStart % 8);
	g_iMenuPage[iPlayer] = iStart / PLAYERS_PER_PAGE;
	new iEnd = iStart + PLAYERS_PER_PAGE;
	if(iEnd > iPlayersNum) iEnd = iPlayersNum;
	new szMenu[512], iLen, iPagesNum = (iPlayersNum / PLAYERS_PER_PAGE + ((iPlayersNum % PLAYERS_PER_PAGE) ? 1 : 0));
	switch(iPagesNum)


	new itemNum = ArraySize(g_aMenuItems[iPlayer]);
	new bool:singlePage = bool:(itemNum < 10);
	new itemPerPage = singlePage ? 9 : ARENAS_MAX_PAGE_ITEMS;
	new i = min(page * itemPerPage, itemNum);
	new start = i - (i % itemPerPage);
	new end = min(start + itemPerPage, itemNum);

	g_iMenuPage[iPlayer] = start / itemPerPage;


}

@GetData(iPlayer, &iWin, &iLose, &iDuel, &bDisplay, &iPlace, &iType, &iTargetPlayer) {
	iWin = g_aPlayer[iPlayer][Win];
	iLose = g_aPlayer[iPlayer][Lose];
	iDuel = iWin + iLose;
	bDisplay = g_aPlayer[iPlayer][Display];
	iPlace = g_aPlayer[iPlayer][ArenaNumber];
	iType = g_aPlayer[iPlayer][Type];
	iTargetPlayer = g_iTargetPlayer[iPlayer];
}