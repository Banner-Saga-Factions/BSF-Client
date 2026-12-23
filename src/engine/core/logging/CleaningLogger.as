package engine.core.logging
{

   /**
    * CleaningLogger — NEW FILE (not in original decompile). BSF patch (#95).
    *
    * The logger the game writes its log through (GameWrapper makes it). debug, info and error are
    * the only way a line reaches the log file, the in-game console or the trace output, so each
    * takes secrets and personal details out here, before any target sees the text.
    *
    * WHY NOT IN Logger ITSELF: the sound add-on carries its own 2013 copy of Logger, and in the
    * packaged game that copy is loaded first and replaces ours. A cleaning step written there runs
    * under the debug launcher, which has no add-ons, and never in a player's game. The same goes
    * for Log, so do not go back to Log.getLogger. This name is in no add-on, and must stay so:
    * tests/addon-classes.test.js checks it. See docs/architecture.md, "The add-ons replace
    * same-named classes too".
    */
   public class CleaningLogger extends Logger
   {

      public function CleaningLogger(param1:String)
      {
         super(param1);
      }

      override public function debug(param1:String) : void
      {
         // Logger drops the line when debug is off, so skip the work of cleaning it.
         if(debugEnabled)
         {
            super.debug(LogPrivacy.scrub(param1));
         }
      }

      override public function info(param1:String) : void
      {
         super.info(LogPrivacy.scrub(param1));
      }

      override public function error(param1:String) : void
      {
         super.error(LogPrivacy.scrub(param1));
      }
   }
}
