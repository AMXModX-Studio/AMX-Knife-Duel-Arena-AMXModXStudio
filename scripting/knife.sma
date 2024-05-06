#include <amxmodx>
#include <reapi>

#define PLUGIN "[ReAPI] Knife Duel"
#define VERSION "0.1"
#define AUTHOR "jbengine"

new const MENU_DUEL_ID = "Show_MainMenu"
new const MENU_PLAYER_ID = "Show_PlayerMenu"

plugin_init() {
    register_plugin(PLUGIN, VERSION, AUTHOR);
    new const cmds[][] = {
        "duel", "say /duel", "say_team /duel"
    };
    for(new i = 0; i < sizeof(cmds); i++) {
        register_clcmd(cmds[i], "@Command_Menu");
    }

    register_menucmd(register_menuid(MENU_DUEL_ID), 1024, "Handle_MainMenu");
}
