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
	Kill2,
	Type
}; new Array:g_aScore;
new g_iSyncDuelInformer;

enum _: ePlayerData {
	bool:ActiveDuel,
	ArenaNumber,
	Name[MAX_NAME_LENGTH]
}
new g_iDuelPlayerData[MAX_PLAYERS + 1][ePlayerData];

enum _: eTypeDuel {
	t1HP = 1,
	t35HP,
	tNONSTOP,
	tONLYLEFTHIT
};

public plugin_natives() {
	register_native("knife_duel_start", "@native_knife_duel_start");
	register_native("knife_duel_user_lose", "@native_knife_duel_user_lose");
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
	iScoreData[ArenaTimer] = DUEL_TIMER;
	iScoreData[Kill1] = iScoreData[Kill2] = 0;
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_player]);
	knife_arena_get(iArena, ARENA_ORIGIN, fOrigin[arg_target]);
	set_entvar(iPlayer, var_origin, fOrigin[arg_player]);
	set_entvar(iTargetPlayer, var_origin, fOrigin[arg_target]);

	g_iDuelPlayerData[iPlayer][ActiveDuel] = true;
	g_iDuelPlayerData[iTargetPlayer][ActiveDuel] = true;

	g_iDuelPlayerData[iPlayer][ArenaNumber] = iArena;
	g_iDuelPlayerData[iTargetPlayer][ArenaNumber] = iArena;

	iScoreData[UserId1] = iPlayer;
	iScoreData[UserId2] = iTargetPlayer;
	iScoreData[Type] = iTypeDuel
	
	set_member(iPlayer, m_iClientHealth, HP);
	set_member(iTargetPlayer, m_iClientHealth, HP);

	get_user_name(iPlayer, g_iDuelPlayerData[iPlayer][Name], MAX_NAME_LENGTH);
	get_user_name(iTargetPlayer, g_iDuelPlayerData[iTargetPlayer][Name], MAX_NAME_LENGTH);
	
	ArraySetArray(g_aScore, iArena, iScoreData);
	knife_arena_set(iArena, ARENA_USE, true);
	set_task(1.0, "duel_count_down", TASK_DUEL_TIMER+iArena, _, _, "a");
}

public duel_count_down(iArena) {
	iArena -= TASK_DUEL_TIMER;

	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new sName[2][MAX_NAME_LENGTH];
	get_user_name(iScoreData[UserId1], sName[0], MAX_NAME_LENGTH-1);
	get_user_name(iScoreData[UserId2], sName[1], MAX_NAME_LENGTH-1);
	if(--iScoreData[ArenaTimer]) {
		set_hudmessage(102, 69, 0, -1.0, 0.16, 0, 0.0, 0.9, 0.1, 0.1, -1);
		ShowSyncHudMsg(iScoreData[UserId1], g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_TIMER", 
			sName[0], iScoreData[Kill1], sName[1], iScoreData[Kill2], iScoreData[ArenaTimer]);
		ShowSyncHudMsg(iScoreData[UserId2], g_iSyncDuelInformer, "%l", LANG_PLAYER, "KNIFE_DUEL_HUD_TIMER", 
			sName[0], iScoreData[Kill1], sName[1], iScoreData[Kill2], iScoreData[ArenaTimer]);
	}
	else {
		if(iScoreData[Kill1] == iScoreData[Kill2]) {
			knife_duel_draw(iArena);
		}
		else if(iScoreData[Kill1] > iScoreData[Kill2]) {
			knife_duel_user_lose(iScoreData[UserId2], false)
		}
		knife_duel_user_lose(iScoreData[UserId1], false)
	}
}

knife_duel_draw(iArena) {
	remove_task(iArena+TASK_DUEL_TIMER);
	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new iPlayer1 = iScoreData[UserId1];
	new iPlayer2 = iScoreData[UserId2];

	knife_arena_set(iArena, ARENA_USE, false);

	for(new i = 0; i < eScore; i++) {
		iScoreData[i] = 0;
	}
	ArraySetArray(g_aScore, iArena, iScoreData);

	g_iDuelPlayerData[iPlayer1][ActiveDuel] = false;
	g_iDuelPlayerData[iPlayer2][ActiveDuel] = false;

	g_iDuelPlayerData[iPlayer1][ArenaNumber] = 0;
	g_iDuelPlayerData[iPlayer2][ArenaNumber] = 0;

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
		knife_duel_user_lose(iPlayer, true);
	}
	else {
		knife_duel_user_lose(iPlayer, false);
	}
}

public knife_duel_user_lose(iPlayerLose, iSurrenge) {
	new iArena = g_iDuelPlayerData[iPlayerLose][ArenaNumber];
	remove_task(iArena+TASK_DUEL_TIMER);
	new iScoreData[eScore];
	ArrayGetArray(g_aScore, iArena, iScoreData);
	new iPlayer1 = iScoreData[UserId1];
	new iPlayer2 = iScoreData[UserId2];

	knife_arena_set(iArena, ARENA_USE, false);

	for(new i = 0; i < eScore; i++) {
		iScoreData[i] = 0;
	}
	ArraySetArray(g_aScore, iArena, iScoreData);

	g_iDuelPlayerData[iPlayer1][ActiveDuel] = false;
	g_iDuelPlayerData[iPlayer2][ActiveDuel] = false;

	g_iDuelPlayerData[iPlayer1][ArenaNumber] = 0;
	g_iDuelPlayerData[iPlayer2][ArenaNumber] = 0;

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

public plugin_init() {
	register_plugin(PLUGIN, VERSION, AUTHOR);
	RegisterHookChain(RG_CBasePlayer_TakeDamage, "@CBasePlayer_TakeDamage_Pre", false);
	RegisterHookChain(RG_CBasePlayer_Killed, "@CBasePlayer_Killed_Post", true);
	@GetArenas();
}

@CBasePlayer_TakeDamage_Pre(iPlayer, inflictor, iAttacker, Float:damage, bitsDamageType) {
	if(g_iDuelPlayerData[iPlayer][ActiveDuel] || g_iDuelPlayerData[iAttacker][ActiveDuel]) {
		if(g_iDuelPlayerData[iPlayer][ActiveDuel] && g_iDuelPlayerData[iAttacker][ActiveDuel]) {
			if(g_iDuelPlayerData[iPlayer][ArenaNumber] != g_iDuelPlayerData[iAttacker][ArenaNumber]) {
				return;
			}
			return;
		}
		return;
	}
}

@CBasePlayer_Killed_Post(this, pevAttacker, iGib) {
	if(g_iDuelPlayerData[this][ActiveDuel]) {
		new iArena = g_iDuelPlayerData[this][ArenaNumber];
		new iScore[eScore];
		ArrayGetArray(g_aScore, iArena, iScore);
		new iPlayer = iScore[UserId1];
		if(this == iPlayer) {
			iScore[Kill2]++;
		}
		else iScore[Kill1]++;
		ArraySetArray(g_aScore, iArena, iScore);
	}
}

@GetArenas() {
	g_aScore = ArrayCreate(eScore);
	new iScore[eScore];
	for(new i = 0; i < knife_arenas_size(); i++) {
		iScore[ArenaTimer] = 
		iScore[UserId1] = 
		iScore[UserId2] = 
		iScore[Kill1] = 
		iScore[Kill2] = 
		iScore[Type] = 0;
		ArrayPushArray(g_aScore, iScore);
	}
}