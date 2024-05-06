#include <amxmodx>
#include <reapi>

#define PLUGIN "[ReAPI] Knife Duel"
#define VERSION "0.1"
#define AUTHOR "jbengine"

#define DUEL_TASK 123

new const MENU_DUEL_ID[] = "Show_MainMenu";
new const MENU_PLAYER_ID[] = "Show_PlayerMenu";
new const MENU_SURRENGE_ID[] = "Show_SurrengeMenu";

new g_iSyncDuelInformer;
enum _: eScore {
	DuelNumber,
	Kill1,
	Kill2
};
enum _: ePlayer {
	Kill,
	LastNick[32],
	bool:ActiveDuel,
	bool:Display,
	DuelNumber,
	Win,
	Lose
};
new g_aPlayer[MAX_PLAYERS + 1][ePlayer];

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
	if(g_aPlayer[iPlayer][ActiveDuel]) return Show_SurrengeMenu(iPlayer);
	else return Show_MainMenu(iPlayer);
}

public client_putinserver(iPlayer) {
	g_aPlayer[iPlayer][LastNick] = "";
	g_aPlayer[iPlayer][ActiveDuel] = false;
	g_aPlayer[iPlayer][Display] = false;
	g_aPlayer[iPlayer][DuelNumber] = 0;
	g_aPlayer[iPlayer][Win] = 0;
	g_aPlayer[iPlayer][Lose] = 0;
}

Show_MainMenu(iPlayer) {
	new iWin = g_aPlayer[iPlayer][Win], 
		iLose = g_aPlayer[iPlayer][Lose], 
		iDuel = iWin + iLose,
		sName[32],
		bool:bDisplay = g_aPlayer[iPlayer][Display];

	if(g_aPlayer[iPlayer][LastNick]) {
		sName = g_aPlayer[iPlayer][LastNick]
	}
	else sName = "\d#";

	new szMenu[512], iKeys = (1<<0|1<<1|1<<2|1<<4|1<<9),
	iLen = formatex(szMenu, charsmax(szMenu), "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TITLE", iDuel, iWin, iLose);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TARGET", 1);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_PLACE", 2);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TYPE", 3);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_LAST", 4, sName);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n^n", iPlayer, "KNIFE_MENU_MAIN_DISPLAY", 5, iPlayer, bDisplay ? "KNIFE_YES" : "KNIFE_NO");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TOP", 6);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_MAIN_TEAM", 7);

	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n%l", iPlayer, "KNIFE_EXIT", 0);

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_DUEL_ID);
}

Show_SurrengeMenu(iPlayer) {
	new szMenu[512], iKeys = (1<<0|1<<9), item = 1,
	iLen = formatex(szMenu, charsmax(szMenu), "%l^n^n", iPlayer, "KNIFE_MENU_SURRENGE_TITLE");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "%l^n", iPlayer, "KNIFE_MENU_LOSE", item);

	for(item = 2; item < 8; item++) {
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n");
	}

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n%l", iPlayer, "KNIFE_BACK", 9);
	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n%l", iPlayer, "KNIFE_EXIT", 0);

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_SURRENGE_ID);
}