package engine.core.logging
{
   import flash.display.Loader;
   import flash.events.ErrorEvent;
   import flash.events.EventPhase;
   import flash.events.IEventDispatcher;
   import flash.events.UncaughtErrorEvent;
   import flash.utils.Dictionary;
   import flash.utils.getQualifiedClassName;

   /**
    * UncaughtErrorWatcher — NEW FILE (not in original decompile). BSF patch (#125).
    *
    * Hears errors that nothing caught and writes one line about each to the game's log. Before
    * this, a player's log said nothing about such an error. It only listens: the game goes on, or
    * stops, exactly as it did.
    *
    * In the packaged game it does not hear an error in a listener on a finished load. For pictures,
    * screens and battle animations LoadListenerGuard calls note() instead. LIMIT: for data files and
    * sound lists nothing does. See docs/architecture.md, "Who hears an error that nothing caught".
    *
    * It never cancels or stops the event, and never reads the error's own words (see
    * UncaughtErrorLine). tests/log-privacy.test.js checks both.
    */
   public class UncaughtErrorWatcher
   {

      private static const CANNOT_WATCH:String = "Errors that nothing catches will not be written to this log: the game cannot watch for them.";

      private static var s_logger:ILogger = null;

      /** True while a line is being written. Writing one runs other code (the console, for one), and
       *  an error in there comes straight back here: answering it could go on for ever. */
      private static var s_writing:Boolean = false;

      /** Errors note() has written, held weakly. They are thrown again, and where the listeners below
       *  do hear that (always under the debug launcher), it must not give a second line. */
      private static var s_noted:Dictionary = new Dictionary(true);

      /** Called once, with the main game file's own events and the log. */
      public static function start(param1:IEventDispatcher, param2:ILogger) : void
      {
         s_logger = param2;
         if(!param1)
         {
            param2.error(CANNOT_WATCH);
            return;
         }
         param1.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,mainErrorHandler);
      }

      /** Called for every file the game loads. An error in a loaded file's own listener goes to that
       *  file's Loader. It reaches the main file only if the Loader is on the screen, and the game
       *  never puts it there. */
      public static function watchFile(param1:Loader) : void
      {
         param1.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,fileErrorHandler);
      }

      /** Called by LoadListenerGuard with something it is about to throw again. */
      public static function note(param1:*) : void
      {
         if(alreadyNoted(param1))
         {
            return;
         }
         // Anything but an error has no identity: remembering a text would silence it for good. So
         // a thrown text can give two lines under the debug launcher. The game throws only errors.
         if(param1 is Error)
         {
            s_noted[param1] = true;
         }
         write(param1);
      }

      private static function alreadyNoted(param1:*) : Boolean
      {
         return param1 is Error && param1 in s_noted;
      }

      private static function mainErrorHandler(param1:UncaughtErrorEvent) : void
      {
         // Anything else came up from a loaded file, and fileErrorHandler has already written it.
         if(param1.eventPhase == EventPhase.AT_TARGET && !alreadyNoted(param1.error))
         {
            write(param1.error);
         }
      }

      private static function fileErrorHandler(param1:UncaughtErrorEvent) : void
      {
         if(!alreadyNoted(param1.error))
         {
            write(param1.error);
         }
      }

      /** Code can throw anything, not only an error, so `thrown` may be of any kind, or null. */
      private static function write(thrown:*) : void
      {
         if(s_writing || !s_logger)
         {
            return;
         }
         s_writing = true;
         try
         {
            var number:int = 0;
            // Do not write Error(thrown): that makes a new error, and its number is always 0.
            if(thrown is Error)
            {
               number = (thrown as Error).errorID;
            }
            else if(thrown is ErrorEvent)
            {
               number = (thrown as ErrorEvent).errorID;
            }
            var line:String = UncaughtErrorLine.next(getQualifiedClassName(thrown),number);
            if(line)
            {
               s_logger.error(line);
            }
         }
         catch(e:*)
         {
            // The log could not be written. Nothing here can say so.
         }
         s_writing = false;
      }
   }
}
