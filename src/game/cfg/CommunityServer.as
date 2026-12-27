package game.cfg
{
   /**
    * New (BSF-Client #135): which server the game signs in to when its start options name none.
    *
    * Only a start with no options at all, as by a double-click, goes to the community server. With options
    * but no --server the game uses this PC, or no server at all when the run mode is DEVELOPER.
    */
   public class CommunityServer
   {
      // The only copy of this address in src/. The privacy line's address is built from it too.
      public static const ADDRESS:String = "https://bsf-server.duckdns.org/";

      public static const THIS_PC:String = "http://localhost:8082/";

      /** What a start with no options is treated as: the same as the Start-menu shortcut. */
      public static function launchOptions() : Array
      {
         return ["--server",ADDRESS,"--factions"];
      }
   }
}
