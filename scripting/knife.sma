#include <amxmodx>
#include <reapi>
#include <knife_arena>

#define PLUGIN "[ReAPI] Knife Duel Menu"
#define VERSION "0.1"
#define AUTHOR "NightMira"

#define TASK_INVITE_TIMER 123
#define INVITE_TIMER 10
#define SETTINGS_ACCESS ADMIN_RCON

native knife_duel_start(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);
native knife_duel_user_lose(iPlayer, iSurrenge = 0);

enum _: ArenaData {
	Id,
	Name,
	coord[3]
}
new const MENU_DUEL_ID[] = "Show_MainMenu";
new const MENU_PLAYER_ID[] = "Show_PlayerMenu";
new const PLAYERS_PER_PAGE = 8
new const MENU_INVITE_ID[] = "Show_InviteMenu";
new const MENU_SURRENGE_ID[] = "Show_SurrengeMenu";

enum _: eTypeDuel {
	t1HP = 1,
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

new g_iTargetPlayer[MAX_PLAYERS + 1], 
	Array:g_aMenuItems[MAX_PLAYERS + 1], 
	g_iMenuPage[MAX_PLAYERS + 1], g_iMaxPlayers,
	g_iInviteTimer[MAX_PLAYERS + 1];

public plugin_init() {
	register_plugin(PLUGIN, VERSION, AUTHOR);

	new const cmds[][] = {
		"duel", "say /duel", "say_team /duel"
	};

	for(new i = 0; i < sizeof(cmds); i++) {
		register_clcmd(cmds[i], "@Command_Menu");
	}
	for (new i = 1; i <= MaxClients; i++) {
		g_aMenuItems[i] = ArrayCreate(1, 0);
	}

	register_menucmd(register_menuid(MENU_DUEL_ID), 1024, "Handle_MainMenu");
	register_menucmd(register_menuid(MENU_SURRENGE_ID), 1024, "Handle_SurrengeMenu");
	register_menucmd(register_menuid(MENU_PLAYER_ID), 1024, "Handle_PlayerMenu");
	register_menucmd(register_menuid(MENU_INVITE_ID), 1024, "Handle_InviteMenu");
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
	g_aPlayer[iPlayer][ArenaNumber] = 0;
	g_aPlayer[iPlayer][Type] = t1HP;
	g_aPlayer[iPlayer][Win] = 0;
	g_aPlayer[iPlayer][Lose] = 0;
}

Show_MainMenu(iPlayer) {
	new iWin, iLose, 
		iDuel, sLastDuelName[MAX_NAME_LENGTH], 
		bDisplay, iFlags, 
		iPlace, sPlace[MAX_NAME_LENGTH], iType, 
		iTargetPlayer, sName[MAX_NAME_LENGTH];

	@GetData(iPlayer, iWin, iLose, iDuel, bDisplay, iPlace, iType, iTargetPlayer);
	format(sLastDuelName, charsmax(sLastDuelName), g_aPlayer[iPlayer][LastNick]);
	iFlags = get_user_flags(iPlayer);
	get_user_name(iTargetPlayer, sName, charsmax(sName));
	knife_arena_get(iPlace, ARENA_NAME, sPlace, charsmax(sPlace));

	new szMenu[512], iKeys = (1<<0|1<<1|1<<2|1<<4|1<<9),
	iLen = formatex(szMenu, charsmax(szMenu), "\w%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TITLE", iDuel, iWin, iLose);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r1. \w%l^n", iPlayer, "KNIFE_MENU_MAIN_TARGET", sName);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r2. \w%l^n", iPlayer, "KNIFE_MENU_MAIN_PLACE", sPlace);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r3. \w%l^n^n", iPlayer, "KNIFE_MENU_MAIN_TYPE", iType);

	if(iTargetPlayer) {
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r4. \w%l^n", iPlayer, "KNIFE_MENU_MAIN_START_DUEL");
		iKeys |= (1<<3);
	}
	else iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\d4. %l^n", iPlayer, "KNIFE_MENU_MAIN_START_DUEL");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r5. \w%l^n^n", iPlayer, "KNIFE_MENU_MAIN_LAST", sLastDuelName);

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r6. \w%l^n^n", iPlayer, "KNIFE_MENU_MAIN_DISPLAY", iPlayer, bDisplay ? "KNIFE_YES" : "KNIFE_NO");

	if(iFlags & SETTINGS_ACCESS) {
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r7. \w%l^n^n", iPlayer, "KNIFE_MENU_MAIN_SETTINGS");
		iKeys |= (1<<6);
	}
	else iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\d7. %l^n^n", iPlayer, "KNIFE_MENU_MAIN_SETTINGS");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\d%l^n", iPlayer, "KNIFE_MENU_MAIN_TOP");
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\d%l^n", iPlayer, "KNIFE_MENU_MAIN_TEAM");

	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r0. \w%l", iPlayer, "KNIFE_EXIT");

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_DUEL_ID);
}

public Handle_MainMenu(iPlayer, iKey) {
	switch(iKey) {
		case 0: {
			return Show_PlayerMenu(iPlayer, g_iMenuPage[iPlayer] = 0);
		}
		case 1: {
			if(g_aPlayer[iPlayer][ArenaNumber] >= knife_arenas_size()) {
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
			knife_settings_open_menu(iPlayer);
		}
	}
	return PLUGIN_HANDLED;
}

Show_SurrengeMenu(iPlayer) {
	new szMenu[512], iKeys = (1<<0|1<<1|1<<9),
	iLen = formatex(szMenu, charsmax(szMenu), "\w%l^n^n", iPlayer, "KNIFE_MENU_SURRENGE_TITLE");

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r1. \w%l^n", iPlayer, "KNIFE_NO");
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r2. \w%l^n", iPlayer, "KNIFE_YES");

	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r0. \w%l", iPlayer, "KNIFE_EXIT");

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_SURRENGE_ID);
}

public Handle_SurrengeMenu(iPlayer, iKey) {
	switch(iKey) {
		case 1: {
			knife_duel_user_lose(iPlayer, .iSurrenge = 1); // 1 - Сдался, 0 - Проиграл
			Show_MainMenu(g_iTargetPlayer[iPlayer]);
			return Show_MainMenu(iPlayer);
		}
	}
	return PLUGIN_HANDLED;
}

Show_PlayerMenu(iPlayer, iPos) {
	if(iPos < 0) 
		return Show_MainMenu(iPlayer);

	ArrayClear(g_aMenuItems[iPlayer]);
	
	for(new i = 1; i <= g_iMaxPlayers; i++)
	{
		if(i == iPlayer) continue;
		ArrayPushCell(g_aMenuItems[iPlayer], i);
	}
	new iPlayersNum = ArraySize(g_aMenuItems[iPlayer]);
	new bool:bSinglePage = bool:(iPlayersNum < PLAYERS_PER_PAGE);

	new itemPerPage = bSinglePage ? 9 : PLAYERS_PER_PAGE;
	new i = min(iPos * itemPerPage, iPlayersNum);
	new start = i - (i % itemPerPage);
	new end = min(start + itemPerPage, iPlayersNum);

	g_iMenuPage[iPlayer] = start / itemPerPage;
	new szMenu[512], iKeys = (1<<9), b,
	iPagesNum = (iPlayersNum / PLAYERS_PER_PAGE + ((iPlayersNum % PLAYERS_PER_PAGE) ? 1 : 0)),
	iTargetPlayer, sTargetName[MAX_NAME_LENGTH], 
	iLen;
	if (bSinglePage)
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\y%l^n^n", "KNIFE_MENU_PLAYER_TITLE");
	else
		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\y%l \r%d/%d^n^n", "KNIFE_MENU_PLAYER_TITLE", iPos + 1, iPagesNum);
	
	for (i = start; i < end; i++)
	{
		iTargetPlayer = ArrayGetCell(g_aMenuItems[iPlayer], i);
		get_user_name(iTargetPlayer, sTargetName, charsmax(sTargetName));

		iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r%d. \w%s^n", b + 1, sTargetName);
		iKeys |= (1<<b);

		b++;
	}

	if (!bSinglePage)
	{
		for (i = b; i < PLAYERS_PER_PAGE; i++)
			iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n");

		if (end < iPlayersNum)
		{
			iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r8. \w%l", "KNIFE_NEXT");
			iKeys |= (1<<7);
		}
		else if (g_iMenuPage[iPlayer])
			iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r8. \d%l", "KNIFE_NEXT");

		if (g_iMenuPage[iPlayer])
		{
			iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r9. \w%l", "KNIFE_BACK");
			iKeys |= (1<<8);
		}
		else
			iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r9. \d%l", "KNIFE_BACK");
	}

	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r0. \w%l", "KNIFE_EXIT");
	iKeys |= (1<<9);

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_PLAYER_ID);
}

public Handle_PlayerMenu(iPlayer, iKey) {
	if (iKey == 9)
		return Show_MainMenu(iPlayer);

	switch (iKey)
	{
		case 8: Show_PlayerMenu(iPlayer, --g_iMenuPage[iPlayer]);
		case 9: Show_PlayerMenu(iPlayer, ++g_iMenuPage[iPlayer]);
		default:
		{
			g_iTargetPlayer[iPlayer] = ArrayGetCell(g_aMenuItems[iPlayer], g_iMenuPage[iPlayer] * PLAYERS_PER_PAGE + iKey);

			return Show_MainMenu(iPlayer);
		}
	}

	return PLUGIN_HANDLED;
}

Show_InviteMenu(iPlayer, iTargetPlayer, ArenaId, iTypeDuel) {
	new sName[32]; get_user_name(iTargetPlayer, sName, charsmax(sName));
	new sArena[ArenaData];
	sArena[Name] = knife_arena_get(ArenaId, ARENA_NAME);
	new szMenu[512], iKeys = (1<<0|1<<1|1<<9), 
	iLen = formatex(szMenu, charsmax(szMenu), "\w%l^n^n", iPlayer, "KNIFE_MENU_INVITE_TITLE", sName, sArena[Name], iTypeDuel);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r1. \w%l", iPlayer, "KNIFE_MENU_INVITE_APPROVE");
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r2. \w%l", iPlayer, "KNIFE_MENU_INVITE_REJECTION");
	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r0. \w%l", iPlayer, "KNIFE_EXIT");

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_INVITE_ID);
}

public Handle_InviteMenu(iPlayer, iKey) {
	new iTargetPlayer = iPlayer;
	for(new i = 0; i <= MAX_PLAYERS; i++) {
		if(g_iTargetPlayer[i] == iPlayer) {
			iPlayer = i;
		}
	}
	switch(iKey) {
		case 0: {
			@StartDuel(iTargetPlayer);
		}
		case 1: {
			@RejectionDuel(iPlayer);
		}
	}
	return PLUGIN_HANDLED;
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

@Invite(iPlayer) {
	new iTargetPlayer = g_iTargetPlayer[iPlayer],
	ArenaId = g_aPlayer[iPlayer][ArenaNumber],
	iTypeDuel = g_aPlayer[iPlayer][Type];

	@Invitation(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);
}

@Invitation(iPlayer, iTargetPlayer, ArenaId, iTypeDuel) {
	g_iInviteTimer[iPlayer] = INVITE_TIMER;
	new aData[3];
	aData[0] = iTargetPlayer;
	aData[1] = ArenaId;
	aData[2] = iTypeDuel;
	set_task(1.0, "@invite_duel", TASK_INVITE_TIMER + iTargetPlayer, aData, 3, "b");
}

@invite_duel(aData[], iPlayer) {
	iPlayer -= TASK_INVITE_TIMER;
	Show_InviteMenu(iPlayer, aData[0], aData[1], aData[2]);
}

@StartDuel(iPlayer) {
	new iTargetPlayer = g_iTargetPlayer[iPlayer],
	ArenaId = g_aPlayer[iPlayer][ArenaNumber],
	iTypeDuel = g_aPlayer[iPlayer][Type];

	knife_duel_start(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);
}

@RejectionDuel(iPlayer) {
	return Show_MainMenu(iPlayer);
}