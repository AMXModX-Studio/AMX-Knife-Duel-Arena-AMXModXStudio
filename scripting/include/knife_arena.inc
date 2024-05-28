#if defined _knife_arena_included
    #endinput
#endif

#define _knife_arena_included

enum ArenaProp
{
    ARENA_NAME,
    ARENA_USE,
    ARENA_ORIGIN,
    ARENA_ORIGIN2,
    ARENA_ORIGIN_SETTED,
};

native knife_arena_create(name[MAX_NAME_LENGTH]);
native any:knife_arena_get(arena, ArenaProp:prop, any:...);
native knife_arena_set(arena, ArenaProp:prop, any:...);

native knife_arenas_size();

native knife_arena_default_get();

native knife_settings_open_menu(id);

native knife_duel_start(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);
native knife_duel_user_lose(iPlayer, iSurrenge = 0);