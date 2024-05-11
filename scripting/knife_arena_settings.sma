/* в будущем часть кода перенесу в .inc */

#pragma compress 1

#include <amxmodx>
#include <fakemeta>
#include <reapi>

#pragma semicolon 1

const ARENAS_MAX_PAGE_ITEMS = 7;

new const COORDINATES_DIR[] = "arena";

new g_sConfigDirPath[PLATFORM_MAX_PATH];

native knife_arena_create(name[MAX_NAME_LENGTH]);

enum _:ArenaData
{
    Arena_Name[MAX_NAME_LENGTH],
    bool:Arena_Use,
    Float:Arena_Origin[3],
    Float:Arena_Origin2[3],
    bool:Arena_OriginSetted,
};

new Array:g_aArenas;

new g_iArenaDefault;

new g_iCurrentArena[MAX_PLAYERS + 1];

new g_iMenuPage[MAX_PLAYERS + 1];
new Array:g_aMenuItems[MAX_PLAYERS + 1];

new const SETTINGS_MENU_ID[] = "Settings Menu";
new const CHOOSE_ARENA_MENU_ID[] = "Choose Arena Menu";
new const COORDINATES_MENU_ID[] = "Coordinates Menu";

public plugin_precache()
{
    register_plugin("Knife Arena Settings", "1.0.0", "WarBans");

    g_aArenas = ArrayCreate(ArenaData, 0);

    for (new i = 1; i <= MaxClients; i++)
        g_aMenuItems[i] = ArrayCreate(1, 0);

    CoordinatesConfig();
}

public plugin_init() 
{
    register_plugin("Settings Menu", "1.0.0", "WarBans");

    register_dictionary("knife.txt");

    register_clcmd("ARENA_NAME", "@Command_ArenaSetName");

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

public plugin_natives()
{
    register_native("knife_arena_create", "@native_arena_create");
    register_native("knife_arena_get", "@native_arena_get");
    register_native("knife_arena_set", "@native_arena_set");

    register_native("knife_arenas_size", "@native_arenas_size");

    register_native("knife_arena_default_get", "@native_arena_default_get");

    register_native("knife_settings_open_menu", "@native_knife_settings_open_menu");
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
