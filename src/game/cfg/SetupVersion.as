package game.cfg
{
   /**
    * New (BSF-Client #139): the version of our setup file, and the rules for reading and comparing one.
    *
    * tests/update-notice.test.js runs this source as JavaScript with the type labels removed. Keep to
    * what both languages share.
    */
   public class SetupVersion
   {
      // The only place this number is kept: raise it before each release build. scripts/build.ps1 reads it
      // from here for the setup file. It is not the game's own 1.10.51, which must stay as it is.
      public static const NUMBER:String = "1.14.0";

      /** The version in this text, or null when it is anything but three numbers. */
      public static function clean(text:String) : String
      {
         var found:Array = /^(\d{1,4})\.(\d{1,4})\.(\d{1,4})(\r?\n)?$/.exec(text ? text : "");
         return found ? found[1] + "." + found[2] + "." + found[3] : null;
      }

      /** Compares number by number, so 1.9.0 is older than 1.14.0. Both must come from clean. */
      public static function isNewer(theirs:String, ours:String) : Boolean
      {
         var a:Array = theirs.split(".");
         var b:Array = ours.split(".");
         for(var i:int = 0; i < 3; i++)
         {
            if(Number(a[i]) != Number(b[i]))
            {
               return Number(a[i]) > Number(b[i]);
            }
         }
         return false;
      }
   }
}
