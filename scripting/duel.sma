#include <amxmodx>
#include <reapi>

#include <knife_arena>

#define PLUGIN "[ReAPI] Knife Duel: Duel"
#define VERSION "0.1"
#define AUTHOR "NightMira"

#define TASK_DUEL_TIMER 123
#define DUEL_TIMER 90

enum _: eScore {
	ArenaTimer,
	UserId1,
	UserId2,
	Kill1,
	Kill2
}; new Array:g_aScore;
new g_iSyncDuelInformer;

enum _: ePlayerData {
	bool:DuelActive,
	ArenaNumber,
	Name[MAX_NAME_LENGTH]
}
new g_iDuelPlayerData[MAX_PLAYERS + 1][ePlayerData];

new Array:g_aArenaData[ArenaProp];

enum _: eTypeDuel {
	t1HP = 0,
	t35HP,
	tNONSTOP,
	tONLYLEFTHIT
};

public plugin_natives() {
	register_native("knife_duel_start", "@native_knife_duel_start");
	register_native("knife_duel_user_lose", "@native_knife_duel_user_lose");
}

@native_knife_duel_start(plugin, argc) {
	enum { arg_player = 0, arg_target, arg_arena, arg_type };

	new iPlayer = get_param(arg_player);
	new iTargetPlayer = get_param(arg_target);
	new iArena = get_param(arg_arena);
	new iTypeDuel = get_param(arg_type);

	new fOrigin[2][3], sArenaName[MAX_NAME_LENGTH], sTypeDuel[MAX_NAME_LENGTH];
	new iScoreData[eScore];
	iScoreData[ArenaTimer] = DUEL_TIMER;
	iScoreData[Kill1] = iScoreData[Kill2] = 0;
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_player]);
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_target]);
	engfunc(EngFunc_SetOrigin, iPlayer, fOrigin[arg_player]);
	engfunc(EngFunc_SetOrigin, iTargetPlayer, fOrigin[arg_target]);

	g_iDuelPlayerData[iPlayer][ActiveDuel] = true;
	g_iDuelPlayerData[iTargetPlayer][ActiveDuel] = true;

	g_iDuelPlayerData[iPlayer][ArenaNumber] = iArena;
	g_iDuelPlayerData[iTargetPlayer][ArenaNumber] = iArena;

	iScoreData[UserId1] = iPlayer;
	iScoreData[UserId2] = iTargetPlayer;

	get_user_name(iPlayer, g_iDuelPlayerData[iPlayer][Name], MAX_NAME_LENGTH);
	get_user_name(iTargetPlayer, g_iDuelPlayerData[iTargetPlayer][Name], MAX_NAME_LENGTH);
	
	ArraySetArray(g_aScore, iArena, iScoreData)
	set_task(1.0, "duel_count_down", TASK_DUEL_TIMER+iArena, _, _, "a");
};

public duel_count_down(iArena) {
	iArena -= TASK_DUEL_TIMER;

	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new sName[2][MAX_NAME_LENGTH];
	get_user_name(iScoreData[UserId1], sName[0], MAX_NAME_LENGTH-1);
	get_user_name(iScoreData[UserId2], sName[1], MAX_NAME_LENGTH-1);
	if(--iScoreData[ArenaTimer]) {
		set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
		ShowSyncHudMsg(iScoreData[UserId1], g_iSyncDuelInformer, "%L", LANG_PLAYER, "KNIFE_DUEL_HUD", 
			sName[0], iScoreData[Kill1], sName[1], iScoreData[Kill2], iScoreData[ArenaTimer]);
		ShowSyncHudMsg(iScoreData[UserId2], g_iSyncDuelInformer, "%L", LANG_PLAYER, "KNIFE_DUEL_HUD", 
			sName[0], iScoreData[Kill1], sName[1], iScoreData[Kill2], iScoreData[ArenaTimer]);
	}
	else 
}