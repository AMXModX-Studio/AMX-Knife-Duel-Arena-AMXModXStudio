/* в будущем часть кода перенесу в .inc */

#pragma compress 1

#include <amxmodx>
#include <reapi>

#pragma semicolon 1

const ARENAS_MAX_PAGE_ITEMS = 7;

native knife_arena_create(name[MAX_NAME_LENGTH]);

enum ArenasData
{
    Arenas_Default,
    Arenas_Current,
}

new g_iArenas[ArenasData];

enum _:ArenaData
{
    Arena_Name[MAX_NAME_LENGTH], 
    Float:Arena_Origin[3],
    Float:Arena_Origin2[3],
};

new Array:g_aArenas;

new g_iMenuPage[MAX_PLAYERS + 1];
new Array:g_aMenuItems[MAX_PLAYERS + 1];

new const SETTINGS_MENU_ID[] = "Settings Menu";
new const CHOOSE_ARENA_MENU_ID[] = "Choose Arena Menu";

public plugin_precache()
{
    register_plugin("Knife Arena Settings", "1.0.0", "WarBans");

    g_aArenas = ArrayCreate(ArenaData, 0);

    for (new i = 1; i <= MaxClients; i++)
        g_aMenuItems[i] = ArrayCreate(1, 0);
}

public plugin_init() 
{
    register_plugin("Settings Menu", "1.0.0", "WarBans");

    register_clcmd("ARENA_NAME", "@Command_ArenaSetName");

    register_menucmd(register_menuid(SETTINGS_MENU_ID), 1023, "@HandleMenu_Settigns");
    register_menucmd(register_menuid(CHOOSE_ARENA_MENU_ID), 1023, "@HandleMenu_ChooseArena");
}

@Command_ArenaSetName(id)
{
    new name[MAX_NAME_LENGTH];

    read_args(name, charsmax(name));
    remove_quotes(name);

    if (!name[0])
        return PLUGIN_HANDLED;

    knife_arena_create(name);

    SettingsMenu_Show(id);
    return PLUGIN_HANDLED;
}

SettingsMenu_Show(id)
{
    new keys;
    new len;
    new text[MAX_MENU_LENGTH];

    SetGlobalTransTarget(id);

    len += formatex(text[len], charsmax(text) - len, "\yНастройки^n^n");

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

    len += formatex(text[len], charsmax(text) - len, "\r0. \wВыход");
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
            amxclient_cmd(id, "messagemode ARENA_NAME");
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
        len += formatex(text[len], charsmax(text) - len, "\y%l^n^n", "KNIFE_SETTINGS_CHOOSE_ARENA");
    else
        len += formatex(text[len], charsmax(text) - len, "\y%l \r%d/%d^n^n", "KNIFE_SETTINGS_CHOOSE_ARENA", g_iMenuPage[id] + 1, ((itemNum - 1) / itemPerPage) + 1);
    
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

            //CoordinatesMenu_Show(id, arenaId);
        }
    }

    return PLUGIN_HANDLED;
}

CoordinatesMenu_Show(id, arena)
{
    g

    new len;
    new key;
    new text[MAX_MENU_LENGTH];

    len += formatex(text[len], charsmax(text) - len, "\y^n^n");

    len += formatex(text
}

public plugin_natives()
{
    register_native("knife_arena_create", "@native_arena_create");
    register_native("knife_arena_size", "@native_arena_size");

    register_native("knife_arenas_set", "@native_arenas_set");
    register_native("knife_arenas_get", "@native_arenas_get");

    register_native("knife_settings_open_menu", "@native_knife_settings_open_menu");
}

@native_arena_create(plugin, argc)
{
    enum { arg_name = 1 };

    new data[ArenaData];
    get_string(arg_name, data[Arena_Name], charsmax(data[Arena_Name]));

    new id = ArrayPushArray(g_aArenas, data);

    if (!g_iArenas[Arenas_Default]) g_iArenas[Arenas_Default] = id;

    return id;
}

@native_arena_size(plugin, argc)
{
    return ArraySize(g_aArenas);
}

@native_arenas_set(plugin, argc)
{
    enum { arg_prop = 1, arg_2 };

    new ArenasData:prop = any:get_param(arg_prop);

    switch (prop)
    {
        case Arenas_Default, Arenas_Current:
        {
            g_iArenas[prop] = any:get_param_byref(arg_2);
        }
        default:
        {
            return false;
        }
    }

    return true;
}

@native_arenas_get(plugin, argc)
{
    enum { arg_prop = 1 };

    new ArenasData:prop = any:get_param(arg_prop);

    switch (prop)
    {
        case Arenas_Default, Arenas_Current:
        {
            return g_iArenas[prop];
        }
        default:
        {
            return false;
        }
    }

    return true;
}

@native_knife_settings_open_menu(plugin, argc)
{
    enum { arg_player = 1 };

    new player = get_param(arg_player);
    
    SettingsMenu_Show(player);

    return true;
}