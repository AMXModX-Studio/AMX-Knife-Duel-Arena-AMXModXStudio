#include <amxmodx>
#include <reapi>
#include <fakemeta>
#include <knife_arena>

#define PLUGIN "[ReAPI] Knife Duel"
#define VERSION "0.1"
#define AUTHOR "NightMira"

#define TASK_INVITE_TIMER 123
#define INVITE_TIMER 10
#define TASK_DUEL_TIMER 123
#define DUEL_TIMER 90
#define SETTINGS_ACCESS ADMIN_RCON

new const ARENAS_MAX_PAGE_ITEMS = 7;
new const PLAYERS_PER_PAGE = 8;

new const MENU_DUEL_ID[] = "Main Menu";
new const MENU_PLAYER_ID[] = "Player Menu";
new const MENU_INVITE_ID[] = "Invite Menu";
new const MENU_SURRENGE_ID[] = "Surrenge Menu";
new const SETTINGS_MENU_ID[] = "Settings Menu";
new const CHOOSE_ARENA_MENU_ID[] = "Choose Arena Menu";
new const COORDINATES_MENU_ID[] = "Coordinates Menu";

new const COORDINATES_DIR[] = "arena";

new g_sConfigDirPath[PLATFORM_MAX_PATH];

enum _: eTypeDuel {
	eTypeDuel_ORIGIN,
	eTypeDuel_NONSTOP,
	eTypeDuel_ONLYLEFTHIT
};

enum _: ePlayer {
	ePlayer_Kill,
	ePlayer_LastNick[MAX_NAME_LENGTH],
	bool:ePlayer_ActiveDuel,
	bool:ePlayer_Display,
	ePlayer_ArenaNumber,
	ePlayer_Type,
	ePlayer_Win,
	ePlayer_Lose
};
new g_aPlayer[MAX_PLAYERS + 1][ePlayer];

new g_iTargetPlayer[MAX_PLAYERS + 1], g_iMaxPlayers,
	g_iInviteTimer[MAX_PLAYERS + 1];


enum _:ArenaData
{
	Arena_Name[MAX_NAME_LENGTH],
	bool:Arena_Use,
	Float:Arena_Origin[3],
	Float:Arena_Origin2[3],
	bool:Arena_OriginSetted
};

new Array:g_aArenas;

new g_iArenaDefault;

new g_iCurrentArena[MAX_PLAYERS + 1];

new g_iMenuPage[MAX_PLAYERS + 1];
new Array:g_aMenuItems[MAX_PLAYERS + 1];

enum _:eScore {
	eScore_Type = 0,
	eScore_ArenaTimer,
	eScore_UserId1,
	eScore_UserId2,
	eScore_Kill1,
	eScore_Kill2
}; 
new Array:g_aScore;
new g_iSyncDuelInformer;

public plugin_precache()
{
	register_plugin(PLUGIN, VERSION, AUTHOR);

	g_aArenas = ArrayCreate(ArenaData, 0);

	for (new i = 1; i <= MaxClients; i++)
		g_aMenuItems[i] = ArrayCreate(1, 0);

	CoordinatesConfig();
}

public plugin_init() {
	register_dictionary("knife.txt");

	register_clcmd("ARENA_NAME", "@Command_ArenaSetName");
	new const cmds[][] = {
		"duel", "say /duel", "say_team /duel"
	};

	for(new i = 0; i < sizeof(cmds); i++) {
		register_clcmd(cmds[i], "@Command_Menu");
	}

	RegisterHookChain(RG_CBasePlayer_TakeDamage, "@CBasePlayer_TakeDamage_Pre", false);
	RegisterHookChain(RG_CBasePlayer_Killed, "@CBasePlayer_Killed_Post", true);
	@GetArenas();

	register_menucmd(register_menuid(MENU_DUEL_ID), 1023, "@Handle_MainMenu");
	register_menucmd(register_menuid(MENU_SURRENGE_ID), 1023, "@Handle_SurrengeMenu");
	register_menucmd(register_menuid(MENU_PLAYER_ID), 1023, "@Handle_PlayerMenu");
	register_menucmd(register_menuid(MENU_INVITE_ID), 1023, "@Handle_InviteMenu");
	register_menucmd(register_menuid(SETTINGS_MENU_ID), 1023, "@HandleMenu_Settigns");
	register_menucmd(register_menuid(CHOOSE_ARENA_MENU_ID), 1023, "@HandleMenu_ChooseArena");
	register_menucmd(register_menuid(COORDINATES_MENU_ID), 1023, "@HandleMenu_Coordinates");
}

CoordinatesConfig()
{
    get_localinfo("amxx_configsdir", g_sConfigDirPath, charsmax(g_sConfigDirPath));
    formatex(g_sConfigDirPath, charsmax(g_sConfigDirPath), "%s/%s", g_sConfigDirPath, COORDINATES_DIR);

    if (!dir_exists(g_sConfigDirPath))
        mkdir(g_sConfigDirPath);

    new filePath[PLATFORM_MAX_PATH];
    rh_get_mapname(filePath, charsmax(filePath));
    formatex(g_sConfigDirPath, charsmax(g_sConfigDirPath), "%s/%s.ini", g_sConfigDirPath, filePath);

    if (file_exists(g_sConfigDirPath))
    {
        new file = fopen(g_sConfigDirPath, "rt");

        if (file)
        {
            new text[128];
            new name[MAX_NAME_LENGTH];
            new origins[3][16];
            new origins2[3][16];
            new data[ArenaData];

            while (!feof(file))
            {
                fgets(file, text, charsmax(text));

                if (text[0] == EOS)
                    continue;

                parse(text, name, charsmax(name), origins[0], charsmax(origins[]), origins[1], charsmax(origins[]), origins[2], charsmax(origins[]),
                    origins2[0], charsmax(origins2[]), origins2[1], charsmax(origins2[]), origins2[2], charsmax(origins2[]));

                data[Arena_Name] = name;

                for (new i = 0; i < 3; i++)
                {
                    data[Arena_Origin][i] = str_to_float(origins[i]);
                    data[Arena_Origin2][i] = str_to_float(origins2[i]);
                }

                data[Arena_OriginSetted] = CheckOrigin(data);

                ArrayPushArray(g_aArenas, data);
            }
        }

        fclose(file);
    }
}

@Command_ArenaSetName(id)
{
    new name[MAX_NAME_LENGTH];

    read_args(name, charsmax(name));
    remove_quotes(name);

    if (name[0] == EOS)
        return PLUGIN_HANDLED;

    knife_arena_create(name);

    SettingsMenu_Show(id);
    return PLUGIN_HANDLED;
}

public @Command_Menu(iPlayer) {
	if(g_aPlayer[iPlayer][ePlayer_ActiveDuel]) {
		return Show_SurrengeMenu(iPlayer);
	}
	else return Show_MainMenu(iPlayer);
}

Show_MainMenu(iPlayer) {
	new iWin, iLose, 
		iDuel, sLastDuelName[MAX_NAME_LENGTH], 
		bDisplay, iFlags, 
		iPlace, sPlace[MAX_NAME_LENGTH], iType, 
		iTargetPlayer, sName[MAX_NAME_LENGTH];

	@GetData(iPlayer, iWin, iLose, iDuel, bDisplay, iPlace, iType, iTargetPlayer);
	format(sLastDuelName, charsmax(sLastDuelName), g_aPlayer[iPlayer][ePlayer_LastNick]);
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

public @Handle_MainMenu(iPlayer, iKey) {
	switch(iKey) {
		case 0: {
			return Show_PlayerMenu(iPlayer, g_iMenuPage[iPlayer] = 0);
		}
		case 1: {
			if(g_aPlayer[iPlayer][ePlayer_ArenaNumber] >= knife_arenas_size()) {
				g_aPlayer[iPlayer][ePlayer_ArenaNumber] = 0;
			}
			else 
				g_aPlayer[iPlayer][ePlayer_ArenaNumber]++;
			return Show_MainMenu(iPlayer);
		}
		case 2: {
			if(g_aPlayer[iPlayer][ePlayer_Type] == eTypeDuel_ONLYLEFTHIT) {
				g_aPlayer[iPlayer][ePlayer_Type] = eTypeDuel_ORIGIN;
			}
			else g_aPlayer[iPlayer][ePlayer_Type]++;
			return Show_MainMenu(iPlayer);
		}
		case 3: {
			@StartDuel(iPlayer);
			return Show_MainMenu(iPlayer);
		}
		case 5: {
			g_aPlayer[iPlayer][ePlayer_Display] = !g_aPlayer[iPlayer][ePlayer_Display];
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

public @Handle_SurrengeMenu(iPlayer, iKey) {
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
		if(i == iPlayer || !is_user_alive(i)) continue;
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

public @Handle_PlayerMenu(iPlayer, iKey) {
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
	knife_arena_get(ArenaId, ARENA_NAME, sArena[Arena_Name], charsmax(sArena[Arena_Name]));
	new szMenu[512], iKeys = (1<<0|1<<1|1<<9), 
	iLen = formatex(szMenu, charsmax(szMenu), "\w%l^n^n", iPlayer, "KNIFE_MENU_INVITE_TITLE", sName, sArena[Arena_Name], iTypeDuel);
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r1. \w%l", iPlayer, "KNIFE_MENU_INVITE_APPROVE");
	iLen += formatex(szMenu[iLen], charsmax(szMenu) - iLen, "\r2. \w%l", iPlayer, "KNIFE_MENU_INVITE_REJECTION");
	formatex(szMenu[iLen], charsmax(szMenu) - iLen, "^n\r0. \w%l", iPlayer, "KNIFE_EXIT");

	return show_menu(iPlayer, iKeys, szMenu, -1, MENU_INVITE_ID);
}

public @Handle_InviteMenu(iPlayer, iKey) {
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

SettingsMenu_Show(id)
{
    new keys;
    new len;
    new text[MAX_MENU_LENGTH];

    SetGlobalTransTarget(id);

    len += formatex(text[len], charsmax(text) - len, "\y%l^n^n", "KNIFE_SETTINGS_TITLE");

    len += formatex(text[len], charsmax(text) - len, "\r1. \w%l^n", "KNIFE_SETTINGS_CREATE_ARENA");
    keys |= MENU_KEY_1;

    if (ArraySize(g_aArenas))
    {
        len += formatex(text[len], charsmax(text) - len, "\r2. \w%l^n", "KNIFE_SETTINGS_CHOOSE_ARENA");
        keys |= MENU_KEY_2;
    }
    else
        len += formatex(text[len], charsmax(text) - len, "\r2. \d%l^n", "KNIFE_SETTINGS_CHOOSE_ARENA");

    len += formatex(text[len], charsmax(text) - len, "^n");
    len += formatex(text[len], charsmax(text) - len, "^n");

    len += formatex(text[len], charsmax(text) - len, "\r0. \w%l", "KNIFE_EXIT");
    keys |= MENU_KEY_0;

    show_menu(id, keys, text, -1, SETTINGS_MENU_ID);
}

@HandleMenu_Settigns(id, key)
{
    if (key == 9)
        return PLUGIN_HANDLED;

    switch (key)
    {
        case 0:
        {
            client_cmd(id, "messagemode ^"ARENA_NAME^"");
        }
        case 1:
        {
            ChooseArenaMenu_Show(id);
        }
    }

    return PLUGIN_HANDLED;
}

ChooseArenaMenu_Show(id, page = 0)
{
    if (page < 0)
        return;

    ArrayClear(g_aMenuItems[id]);

    new arenasNum = ArraySize(g_aArenas);
    new data[ArenaData];

    for (new i = 0; i < arenasNum; i++)
    {
        ArrayPushCell(g_aMenuItems[id], i);
    }

    new itemNum = ArraySize(g_aMenuItems[id]);
    new bool:singlePage = bool:(itemNum < 10);
    new itemPerPage = singlePage ? 9 : ARENAS_MAX_PAGE_ITEMS;
    new i = min(page * itemPerPage, itemNum);
    new start = i - (i % itemPerPage);
    new end = min(start + itemPerPage, itemNum);

    g_iMenuPage[id] = start / itemPerPage;

    new keys;
    new len;
    new index;
    new item;
    new text[MAX_MENU_LENGTH];

    SetGlobalTransTarget(id);

    if (singlePage)
        len += formatex(text[len], charsmax(text) - len, "\y%l^n^n", "KNIFE_SETTINGS_CHOOSE_ARENA_TITLE");
    else
        len += formatex(text[len], charsmax(text) - len, "\y%l \r%d/%d^n^n", "KNIFE_SETTINGS_CHOOSE_ARENA_TITLE", g_iMenuPage[id] + 1, ((itemNum - 1) / itemPerPage) + 1);
    
    for (i = start; i < end; i++)
    {
        index = ArrayGetCell(g_aMenuItems[id], i);
        ArrayGetArray(g_aArenas, index, data);

        len += formatex(text[len], charsmax(text) - len, "\r%d. \w%s^n", item + 1, data[Arena_Name]);
        keys |= (1<<item);

        item++;
    }

    if (!singlePage)
    {
        for (i = item; i < ARENAS_MAX_PAGE_ITEMS; i++)
            len += formatex(text[len], charsmax(text) - len, "^n");

        if (end < itemNum)
        {
            len += formatex(text[len], charsmax(text) - len, "^n\r8. \w%l", "KNIFE_NEXT");
            keys |= MENU_KEY_8;
        }
        else if (g_iMenuPage[id])
            len += formatex(text[len], charsmax(text) - len, "^n\r8. \d%l", "KNIFE_NEXT");

        if (g_iMenuPage[id])
        {
            len += formatex(text[len], charsmax(text) - len, "^n\r9. \w%l", "KNIFE_BACK");
            keys |= MENU_KEY_9;
        }
        else
            len += formatex(text[len], charsmax(text) - len, "^n\r9. \d%l", "KNIFE_BACK");
    }

    len += formatex(text[len], charsmax(text) - len, "^n\r0. \w%l", "KNIFE_EXIT");
    keys |= MENU_KEY_0;

    show_menu(id, keys, text, -1, CHOOSE_ARENA_MENU_ID);
}

@HandleMenu_ChooseArena(id, key)
{
    if (key == 9)
        return PLUGIN_HANDLED;

    switch (key)
    {
        case 8: ChooseArenaMenu_Show(id, --g_iMenuPage[id]);
        case 9: ChooseArenaMenu_Show(id, ++g_iMenuPage[id]);
        default:
        {
            new arenaId = ArrayGetCell(g_aMenuItems[id], g_iMenuPage[id] * ARENAS_MAX_PAGE_ITEMS + key);

            CoordinatesMenu_Show(id, arenaId);
        }
    }

    return PLUGIN_HANDLED;
}

CoordinatesMenu_Show(id, arena)
{
    g_iCurrentArena[id] = arena;

    new len;
    new keys;
    new text[MAX_MENU_LENGTH];

    SetGlobalTransTarget(id);

    new data[ArenaData];
    ArrayGetArray(g_aArenas, arena, data);

    len += formatex(text[len], charsmax(text) - len, "\y%s^n^n", data[Arena_Name]);

    if (data[Arena_OriginSetted])
    {
        len += formatex(text[len], charsmax(text) - len, "\r1. \w%l 1^n", "KNIFE_COORDINATES_MOVE_POINT");
        keys |= MENU_KEY_1;

        len += formatex(text[len], charsmax(text) - len, "\r2. \w%l 2^n^n", "KNIFE_COORDINATES_MOVE_POINT");
        keys |= MENU_KEY_2;
    }
    else
    {
        len += formatex(text[len], charsmax(text) - len, "\r1. \d%l 1^n", "KNIFE_COORDINATES_MOVE_POINT");
        len += formatex(text[len], charsmax(text) - len, "\r2. \d%l 2^n^n", "KNIFE_COORDINATES_MOVE_POINT");
    }

    len += formatex(text[len], charsmax(text) - len, "\r3. \w%l 1^n", "KNIFE_COORDINATES_SET_POINT");
    keys |= MENU_KEY_3;

    len += formatex(text[len], charsmax(text) - len, "\r4. \w%l 2^n^n", "KNIFE_COORDINATES_SET_POINT");
    keys |= MENU_KEY_4;

    if (data[Arena_OriginSetted])
    {
        len += formatex(text[len], charsmax(text) - len, "\r5. \w%l^n", "KNIFE_COORDINATES_SAVE");
        keys |= MENU_KEY_5;
    }
    else
        len += formatex(text[len], charsmax(text) - len, "\r5. \d%l^n", "KNIFE_COORDINATES_SAVE");

    len += formatex(text[len], charsmax(text) - len, "^n^n");

    len += formatex(text[len], charsmax(text) - len, "\r9. \w%l^n", "KNIFE_BACK");
    keys |= MENU_KEY_9;

    len += formatex(text[len], charsmax(text) - len, "\r0. \w%l", "KNIFE_EXIT");
    keys |= MENU_KEY_0;

    show_menu(id, keys, text, -1, COORDINATES_MENU_ID);
}

@HandleMenu_Coordinates(id, key)
{
    if (key == 9)
        return PLUGIN_HANDLED;

    new arena = g_iCurrentArena[id];

    new data[ArenaData];
    ArrayGetArray(g_aArenas, arena, data);

    switch (key)
    {
        case 0:
        {
            if (!data[Arena_OriginSetted])
            {
                CoordinatesMenu_Show(id, arena);
                return PLUGIN_HANDLED;
            }

            new Float:vecOrigin[3];

            for (new i = 0; i < 3; i++) 
                vecOrigin[i] = data[Arena_Origin][i];

            engfunc(EngFunc_SetOrigin, id, vecOrigin);
        }
        case 1:
        {
            if (!data[Arena_OriginSetted])
            {
                CoordinatesMenu_Show(id, arena);
                return PLUGIN_HANDLED;
            }

            new Float:vecOrigin[3];

            for (new i = 0; i < 3; i++) 
                vecOrigin[i] = data[Arena_Origin2][i];

            engfunc(EngFunc_SetOrigin, id, vecOrigin);
        }
        case 2:
        {
            new Float:vecOrigin[3];
            get_entvar(id, var_origin, vecOrigin);

            for (new i = 0; i < 3; i++)
                data[Arena_Origin][i] = vecOrigin[i];

            data[Arena_OriginSetted] = CheckOrigin(data);

            ArraySetArray(g_aArenas, arena, data);
        }
        case 3:
        {
            new Float:vecOrigin[3];
            get_entvar(id, var_origin, vecOrigin);

            for (new i = 0; i < 3; i++)
                data[Arena_Origin2][i] = vecOrigin[i];

            data[Arena_OriginSetted] = CheckOrigin(data);

            ArraySetArray(g_aArenas, arena, data);
        }
        case 4:
        {
            CoordinatesSave();
        }
        case 8:
	{
            ChooseArenaMenu_Show(id, g_iMenuPage[id]);
            return PLUGIN_HANDLED;
        }
    }

    CoordinatesMenu_Show(id, arena);
    return PLUGIN_HANDLED;
}

CoordinatesSave()
{
    if (file_exists(g_sConfigDirPath))
    {
        delete_file(g_sConfigDirPath);
    }

    new file = fopen(g_sConfigDirPath, "wt");

    if (file)
    {
        new data[ArenaData];

        for (new i = 0; i < ArraySize(g_aArenas); i++)
        {
            ArrayGetArray(g_aArenas, i, data);

            new Float:vecOrigin[3];
            new Float:vecOrigin2[3];

            for (new i = 0; i < 3; i++) 
            {
                vecOrigin[i] = data[Arena_Origin][i];
                vecOrigin2[i] = data[Arena_Origin2][i];
            }

            fprintf(file, "^"%s^" ^"%f^" ^"%f^" ^"%f^" ^"%f^" ^"%f^" ^"%f^"^n", data[Arena_Name], vecOrigin[0], vecOrigin[1], vecOrigin[2], vecOrigin2[0], vecOrigin2[1], vecOrigin2[2]);
        }

        fclose(file);
    }
}

@GetData(iPlayer, &iWin, &iLose, &iDuel, &bDisplay, &iPlace, &iType, &iTargetPlayer) {
	iWin = g_aPlayer[iPlayer][ePlayer_Win];
	iLose = g_aPlayer[iPlayer][ePlayer_Lose];
	iDuel = iWin + iLose;
	bDisplay = g_aPlayer[iPlayer][ePlayer_Display];
	iPlace = g_aPlayer[iPlayer][ePlayer_ArenaNumber];
	iType = g_aPlayer[iPlayer][ePlayer_Type];
	iTargetPlayer = g_iTargetPlayer[iPlayer];
}

@Invite(iPlayer) {
	new iTargetPlayer = g_iTargetPlayer[iPlayer],
	ArenaId = g_aPlayer[iPlayer][ePlayer_ArenaNumber],
	iTypeDuel = g_aPlayer[iPlayer][ePlayer_Type];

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
	ArenaId = g_aPlayer[iPlayer][ePlayer_ArenaNumber],
	iTypeDuel = g_aPlayer[iPlayer][ePlayer_Type];

	knife_duel_start(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);
}

@RejectionDuel(iPlayer) {
	return Show_MainMenu(iPlayer);
}

public client_putinserver(iPlayer) {
	g_aPlayer[iPlayer][ePlayer_LastNick] = "";
	g_aPlayer[iPlayer][ePlayer_ActiveDuel] = false;
	g_aPlayer[iPlayer][ePlayer_Display] = false;
	g_aPlayer[iPlayer][ePlayer_ArenaNumber] = 0;
	g_aPlayer[iPlayer][ePlayer_Type] = eTypeDuel_ORIGIN;
	g_aPlayer[iPlayer][ePlayer_Win] = 0;
	g_aPlayer[iPlayer][ePlayer_Lose] = 0;
}

public plugin_natives() {
	register_native("knife_arena_create", "@native_arena_create");
	register_native("knife_arena_get", "@native_arena_get");
	register_native("knife_arena_set", "@native_arena_set");

	register_native("knife_arenas_size", "@native_arenas_size");

	register_native("knife_arena_default_get", "@native_arena_default_get");

	register_native("knife_settings_open_menu", "@native_knife_settings_open_menu");

	register_native("knife_duel_start", "@native_knife_duel_start");
	register_native("knife_duel_user_lose", "@native_knife_duel_user_lose");
}

@native_arena_create(plugin, argc)
{
    enum { arg_name = 1 };

    new data[ArenaData];
    get_string(arg_name, data[Arena_Name], charsmax(data[Arena_Name]));

    new id = ArrayPushArray(g_aArenas, data);

    if (!g_iArenaDefault) g_iArenaDefault = id;

    return id;
}

@native_arena_get(plugin, argc)
{
    enum { arg_arena = 1, arg_prop, arg_3, arg_4 };

    new arena = get_param(arg_arena);

    // check valid arena...

    new data[ArenaData];
    ArrayGetArray(g_aArenas, arena, data);

    new prop = get_param(arg_prop);

    switch (prop)
    {
        case ARENA_NAME:
        {
            set_string(arg_3, data[Arena_Name], get_param_byref(arg_4));
        }
        case ARENA_USE:
        {
            return data[Arena_Use];
        }
        case ARENA_ORIGIN:
        {
            set_array_f(arg_3, data[Arena_Origin], sizeof(data[Arena_Origin]));
        }
        case ARENA_ORIGIN2:
        {
            set_array_f(arg_3, data[Arena_Origin2], sizeof(data[Arena_Origin2]));
        }
        case ARENA_ORIGIN_SETTED:
        {
            return data[Arena_OriginSetted];
        }
        default:
        {
            return false;
        }
    }

    return true;
}

@native_arena_set(plugin, argc)
{
    enum { arg_arena = 1, arg_prop, arg_3 };

    new arena = get_param(arg_arena);

    // check valid arena...

    new data[ArenaData];
    ArrayGetArray(g_aArenas, arena, data);

    new prop = get_param(arg_prop);

    switch (prop)
    {
        case ARENA_NAME:
        {
            get_string(arg_3, data[Arena_Name], charsmax(data[Arena_Name]));
        }
        case ARENA_USE:
        {
            data[Arena_Use] = bool:get_param_byref(arg_3);
        }
        case ARENA_ORIGIN:
        {
            get_array_f(arg_3, data[Arena_Origin], sizeof(data[Arena_Origin]));
        }
        case ARENA_ORIGIN2:
        {
            get_array_f(arg_3, data[Arena_Origin2], sizeof(data[Arena_Origin2]));
        }
        case ARENA_ORIGIN_SETTED:
        {
            data[Arena_OriginSetted] = bool:get_param_byref(arg_3);
        }
        default:
        {
            return false;
        }
    }

    ArraySetArray(g_aArenas, arena, data);
    return true;
}

@native_arenas_size(plugin, argc)
{
    return ArraySize(g_aArenas);
}

@native_arena_default_get(plugin, argc)
{
    return g_iArenaDefault;
}

@native_knife_settings_open_menu(plugin, argc)
{
    enum { arg_player = 1 };

    new player = get_param(arg_player);
    
    SettingsMenu_Show(player);

    return true;
}

bool:CheckOrigin(data[ArenaData])
{
    if (data[Arena_Origin][0] && data[Arena_Origin][1] && data[Arena_Origin][2] && data[Arena_Origin2][0] && data[Arena_Origin2][1] && data[Arena_Origin2][2])
        return true;

    return false;
}

@native_knife_duel_start(plugin, argc) {
	enum { arg_player = 0, arg_target, arg_arena, arg_type, arg_hp };

	new iPlayer = get_param(arg_player);
	new iTargetPlayer = get_param(arg_target);
	new iArena = get_param(arg_arena);
	new iTypeDuel = get_param(arg_type);
	new HP = get_param(arg_hp);

	new fOrigin[2][3];
	new iScoreData[eScore];
	iScoreData[eScore_ArenaTimer] = DUEL_TIMER;
	iScoreData[eScore_Kill1] = iScoreData[eScore_Kill2] = 0;
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_player]);
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_target]);
	set_entvar(iPlayer, var_origin, fOrigin[arg_player]);
	set_entvar(iTargetPlayer, var_origin, fOrigin[arg_target]);

	g_aPlayer[iPlayer][ePlayer_ActiveDuel] = true;
	g_aPlayer[iTargetPlayer][ePlayer_ActiveDuel] = true;

	g_aPlayer[iPlayer][ePlayer_ArenaNumber] = iArena;
	g_aPlayer[iTargetPlayer][ePlayer_ArenaNumber] = iArena;

	iScoreData[eScore_UserId1] = iPlayer;
	iScoreData[eScore_UserId2] = iTargetPlayer;
	iScoreData[eScore_Type] = iTypeDuel;
	
	set_member(iPlayer, m_iClientHealth, HP);
	set_member(iTargetPlayer, m_iClientHealth, HP);
	
	ArraySetArray(g_aScore, iArena, iScoreData);
	knife_arena_set(iArena, ARENA_USE, true);
	set_task(1.0, "duel_count_down", TASK_DUEL_TIMER+iArena, _, _, "a");
}

public duel_count_down(iArena) {
	iArena -= TASK_DUEL_TIMER;

	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new sName[2][MAX_NAME_LENGTH];
	get_user_name(iScoreData[eScore_UserId1], sName[0], MAX_NAME_LENGTH-1);
	get_user_name(iScoreData[eScore_UserId2], sName[1], MAX_NAME_LENGTH-1);
	if(--iScoreData[eScore_ArenaTimer]) {
		set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
		ShowSyncHudMsg(iScoreData[eScore_UserId1], g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_TIMER", 
			sName[0], iScoreData[eScore_Kill1], sName[1], iScoreData[eScore_Kill2], iScoreData[eScore_ArenaTimer]);
		ShowSyncHudMsg(iScoreData[eScore_UserId2], g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_TIMER", 
			sName[0], iScoreData[eScore_Kill1], sName[1], iScoreData[eScore_Kill2], iScoreData[eScore_ArenaTimer]);
	}
	else {
		if(iScoreData[eScore_Kill1] == iScoreData[eScore_Kill2]) {
			knife_duel_draw(iArena);
		}
		else if(iScoreData[eScore_Kill1] > iScoreData[eScore_Kill2]) {
			knife_duel_user_lose(iScoreData[eScore_UserId2], false)
		}
		knife_duel_user_lose(iScoreData[eScore_UserId1], false)
	}
}

knife_duel_draw(iArena) {
	remove_task(iArena+TASK_DUEL_TIMER);
	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new iPlayer1 = iScoreData[eScore_UserId1];
	new iPlayer2 = iScoreData[eScore_UserId2];

	knife_arena_set(iArena, ARENA_USE, false);

	for(new i = 0; i < eScore; i++) {
		iScoreData[i] = 0;
	}
	ArraySetArray(g_aScore, iArena, iScoreData);

	g_aPlayer[iPlayer1][ePlayer_ActiveDuel] = false;
	g_aPlayer[iPlayer2][ePlayer_ActiveDuel] = false;

	g_aPlayer[iPlayer1][ePlayer_ArenaNumber] = 0;
	g_aPlayer[iPlayer2][ePlayer_ArenaNumber] = 0;

	set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
	ShowSyncHudMsg(iPlayer1, g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_DRAW");
	ShowSyncHudMsg(iPlayer2, g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_DRAW");
	
	set_member(iPlayer1, m_flRespawnPending, get_gametime() + 5);
	set_member(iPlayer2, m_flRespawnPending, get_gametime() + 5);
}

@native_knife_duel_user_lose(plugin, argc) {
	enum {arg_player = 0, arg_surrenge};
	new iPlayer = get_param(arg_player);
	new iSurrenge = get_param(arg_surrenge);
	if(iSurrenge) {
		_knife_duel_user_lose(iPlayer, true);
	}
	else {
		_knife_duel_user_lose(iPlayer, false);
	}
}

public _knife_duel_user_lose(iPlayerLose, iSurrenge) {
	new iArena = g_aPlayer[iPlayerLose][ePlayer_ArenaNumber];
	remove_task(iArena+TASK_DUEL_TIMER);
	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new iPlayer1 = iScoreData[eScore_UserId1];
	new iPlayer2 = iScoreData[eScore_UserId2];

	knife_arena_set(iArena, ARENA_USE, false);

	for(new i = 0; i < eScore; i++) {
		iScoreData[i] = 0;
	}
	ArraySetArray(g_aScore, iArena, iScoreData);

	g_aPlayer[iPlayer1][ePlayer_ActiveDuel] = false;
	g_aPlayer[iPlayer2][ePlayer_ActiveDuel] = false;

	g_aPlayer[iPlayer1][ePlayer_ArenaNumber] = 0;
	g_aPlayer[iPlayer2][ePlayer_ArenaNumber] = 0;

	if(iPlayerLose == iPlayer1) {
		set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
		ShowSyncHudMsg(iPlayer1, g_iSyncDuelInformer, "%l", LANG_PLAYER, 
		iSurrenge ? "KNIFE_DUEL_HUD_SURRENGE" : "KNIFE_DUEL_HUD_LOSE");
		ShowSyncHudMsg(iPlayer2, g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_WIN");
	}
	else {
		set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
		ShowSyncHudMsg(iPlayer1, g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_WIN");
		ShowSyncHudMsg(iPlayer2, g_iSyncDuelInformer, "%l", LANG_PLAYER, 
		iSurrenge ? "KNIFE_DUEL_HUD_SURRENGE" : "KNIFE_DUEL_HUD_LOSE");
	}

	set_member(iPlayer1, m_flRespawnPending, get_gametime() + 5);
	set_member(iPlayer2, m_flRespawnPending, get_gametime() + 5);
}

@CBasePlayer_TakeDamage_Pre(iPlayer, inflictor, iAttacker, Float:damage, bitsDamageType) {
	if(g_aPlayer[iPlayer][ePlayer_ActiveDuel] || g_aPlayer[iAttacker][ePlayer_ActiveDuel]) {
		if(g_aPlayer[iPlayer][ePlayer_ActiveDuel] && g_aPlayer[iAttacker][ePlayer_ActiveDuel]) {
			if(g_aPlayer[iPlayer][ePlayer_ArenaNumber] != g_aPlayer[iAttacker][ePlayer_ArenaNumber]) {
				return;
			}
			return;
		}
		return;
	}
}

@CBasePlayer_Killed_Post(this, pevAttacker, iGib) {
	if(g_aPlayer[this][ePlayer_ActiveDuel]) {
		new iArena = g_aPlayer[this][ePlayer_ArenaNumber];
		new iScore[eScore];
		ArrayGetArray(g_aScore, iArena, iScore);
		new iPlayer = iScore[eScore_UserId1];
		if(this == iPlayer) {
			iScore[eScore_Kill2]++;
		}
		else iScore[eScore_Kill1]++;
		ArraySetArray(g_aScore, iArena, iScore);
	}
}

@GetArenas() {
	g_aScore = ArrayCreate(eScore);
	new iScore[eScore];
	for(new i = 0; i < knife_arenas_size(); i++) {
		iScore[eScore_ArenaTimer] = 
		iScore[eScore_UserId1] = 
		iScore[eScore_UserId2] = 
		iScore[eScore_Kill1] = 
		iScore[eScore_Kill2] = 
		iScore[eScore_Type] = 0;
		ArrayPushArray(g_aScore, iScore);
	}
}