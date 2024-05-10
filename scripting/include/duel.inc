native knife_arena_get(ArenasId);
native knife_arena_size();
native knife_settings_open_menu(iPlayer);
native knife_duel_user_lose(iPlayer, iType);
native knife_duel_start(iPlayer, iTargetPlayer, ArenaId, iTypeDuel);

enum _:ArenaData
{
    Arena_Name[MAX_NAME_LENGTH],
    bool:Arena_Use,
    Float:Arena_Origin[3],
    Float:Arena_Origin2[3],
    bool:Arena_OriginSetted,
};