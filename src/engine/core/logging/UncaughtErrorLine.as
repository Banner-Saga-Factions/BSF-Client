package engine.core.logging
{

   /**
    * UncaughtErrorLine — NEW FILE (not in original decompile). BSF patch (#125).
    *
    * The words of the log line for an error that nothing caught, and the rules for holding repeats
    * back. UncaughtErrorWatcher hears the error and writes the line.
    *
    * WHAT IT IS GIVEN: only the kind of error and its number, never the error itself. An error's
    * message can hold a unit's name or a file's address inside a sentence, and LogPrivacy would let
    * that through, because it knows field names and shapes, not meaning.
    *
    * tests/log-privacy.test.js runs this source as JavaScript with the type labels removed. Keep
    * to what both languages share: no `for each`, no `as`, no Vector, no Dictionary.
    */
   public class UncaughtErrorLine
   {

      /** An error can come back on every frame, so after the first few only the 10th, 100th,
       *  1,000th and so on are written. */
      private static const FIRST_FEW:int = 5;

      private static const MOST_LINES:int = 200;

      private static var s_times:Object = {};

      private static var s_lines:int = 0;

      /** The line to write, or null when this one is held back. */
      public static function next(kind:String, number:int) : String
      {
         if(s_lines >= MOST_LINES)
         {
            return null;
         }
         // "flash.errors::IOError" is written as "IOError".
         var what:String = kind.substring(kind.lastIndexOf(":") + 1) + (number == 0 ? ", no number" : " #" + number);
         var times:int = s_times[what] ? s_times[what] + 1 : 1;
         s_times[what] = times;
         if(times > FIRST_FEW && !isPowerOfTen(times))
         {
            return null;
         }
         s_lines++;
         return "Nothing caught this error: " + what + " (time " + times + ")" + (s_lines == MOST_LINES ? ". No more of these lines will be written in this run." : "");
      }

      private static function isPowerOfTen(times:int) : Boolean
      {
         while(times % 10 == 0)
         {
            times = times / 10;
         }
         return times == 1;
      }
   }
}
