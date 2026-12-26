package game.session
{
   /**
    * New (#91): the saved-party rules that need no game objects. tests/saved-parties.test.js runs this file
    * as JavaScript with the type labels removed, so keep to the part of the language both share.
    */
   public class SavedParties
   {
      /** The server's limits (bsf-server/src/services/roster.ts). */
      public static const SLOTS:int = 5;

      public static const MAX_NAME:int = 24;

      /**
       * The server's list as SLOTS entries: {name, party, missing}, or null for an empty slot.
       * Null when the reply is not a list, so that the panel never shows five empty slots by mistake.
       */
      public static function fromReply(reply:Object) : Array
      {
         if(!reply || !(reply.parties is Array))
         {
            return null;
         }
         var slots:Array = [];
         var i:int = 0;
         for(i = 0; i < SLOTS; i++)
         {
            slots.push(null);
         }
         for(i = 0; i < reply.parties.length; i++)
         {
            var saved:Object = reply.parties[i];
            if(saved && saved.slot >= 0 && saved.slot < SLOTS && saved.party is Array)
            {
               slots[saved.slot] = {
                  "name":String(saved.name),
                  "party":saved.party,
                  "missing":saved.missing is Array ? saved.missing : []
               };
            }
         }
         return slots;
      }

      /**
       * The units of a saved party that may be loaded, in the saved order. A unit must be in the game's own
       * roster (PartyDef.reset throws half way at one that is not) and not be one the server called missing
       * (it refuses the whole party for one).
       */
      public static function unitsToLoad(saved:Object, roster:Array) : Array
      {
         var kept:Array = [];
         for(var i:int = 0; i < saved.party.length; i++)
         {
            var id:String = saved.party[i];
            if(roster.indexOf(id) >= 0 && saved.missing.indexOf(id) < 0 && kept.indexOf(id) < 0)
            {
               kept.push(id);
            }
         }
         return kept;
      }

      /** The name as it will be stored: no control characters, no spaces at the ends. "" means no name. */
      public static function cleanName(text:String) : String
      {
         return text.replace(/[\x00-\x1f\x7f]/g," ").replace(/^\s+|\s+$/g,"").substr(0,MAX_NAME).replace(/\s+$/,"");
      }

      /** A player's text made safe to show in the game's dialogs, which read their text as HTML. */
      public static function escapeHtml(text:String) : String
      {
         return text.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
      }
   }
}
