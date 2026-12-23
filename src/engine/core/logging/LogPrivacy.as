package engine.core.logging
{
   import engine.mod.ModBridge;
   import flash.filesystem.File;

   /**
    * LogPrivacy — NEW FILE (not in original decompile). BSF patch (#64, #95).
    *
    * Players share the game's log to report bugs, so it must not hold anything that lets someone
    * sign in as them or shows who they are. CleaningLogger passes every line through scrub() before
    * any target (file, console, trace) sees it, so a line added later is covered too.
    *
    * What scrub() takes out:
    *   - values handed to protect(): the session key, the Steam proof, the Discord hand-off key;
    *   - the value of every JSON field the mod bridge calls secret (ModBridge.SECRET_FIELDS and
    *     QUOTED_SECRET_FIELDS, shared so there is one list), plus chat text and players' names;
    *   - a session key in a web address, even one never handed to protect();
    *   - all but the last four digits of a Steam ID;
    *   - the Windows user name in a file path.
    *
    * What it leaves on purpose: account numbers and unit ids. Two players' logs of one broken
    * battle are matched by them (docs/battle-engine.md, "Common desync patterns").
    *
    * LIMIT: it knows field names and shapes, not meaning. A player's chat line or name glued into
    * an ordinary sentence passes, so a new log line must not print one.
    *
    * tests/log-privacy.test.js runs this source as JavaScript with the type labels removed. Keep
    * to what both languages share: no `for each`, no `as`, no Vector, no Dictionary.
    */
   public class LogPrivacy
   {

      /** Fields that are private in a shared log but that a mod host may see: chat text, names. */
      private static const PERSONAL_FIELDS:Array = ["msg","username","display_name","account_display_name","user_display_name","display_names","ranked_display_names","vbb_name"];

      /** A shorter value is not registered: blanking "1" everywhere would ruin the log. */
      private static const MIN_SECRET_LENGTH:int = 8;

      private static const WITHHELD:String = "[log line withheld: it could not be checked for private details]";

      private static var s_secrets:Array = [];

      private static var s_labels:Array = [];

      /** Patterns for this computer's own folders, and what each is replaced by. */
      private static var s_folderPatterns:Array = null;

      private static var s_folderLabels:Array = null;

      /** Remember an exact value that must never be logged. Kept for the whole run: a reply or an
       *  error can still quote a key after the game has dropped it. */
      public static function protect(secret:String, label:String) : void
      {
         if(!secret || secret.length < MIN_SECRET_LENGTH || s_secrets.indexOf(secret) >= 0)
         {
            return;
         }
         s_secrets.push(secret);
         s_labels.push(label);
      }

      /** The same text without its private parts. Fails closed: a line that could not be checked
       *  is withheld, because losing a line beats leaking a key. */
      public static function scrub(text:String) : String
      {
         if(!text)
         {
            return text;
         }
         try
         {
            return scrubFolders(scrubNumbers(scrubFields(scrubSecrets(text))));
         }
         catch(e:Error)
         {
         }
         return WITHHELD;
      }

      /** What the log may say about a chat line: its length, or the text when the server itself wrote
       *  it, such as "Battle results could not be saved". The server lets no player use that name. */
      public static function chatText(user:int, username:String, msg:String) : String
      {
         if(user == 0 && username == "[server]")
         {
            return "from the server: " + msg;
         }
         return (msg ? msg.length : 0) + " characters";
      }

      private static function scrubSecrets(text:String) : String
      {
         var i:int = 0;
         while(i < s_secrets.length)
         {
            if(text.indexOf(s_secrets[i]) >= 0)
            {
               text = text.split(s_secrets[i]).join(s_labels[i]);
            }
            i++;
         }
         return text;
      }

      private static function scrubFields(text:String) : String
      {
         if(text.indexOf("\"") < 0)
         {
            return text;
         }
         var fields:Array = ModBridge.SECRET_FIELDS.concat(ModBridge.QUOTED_SECRET_FIELDS,PERSONAL_FIELDS);
         var i:int = 0;
         while(i < fields.length)
         {
            text = blankField(text,"\"" + fields[i] + "\"");
            i++;
         }
         return text;
      }

      /** Replaces the value after every `"name":`. Works on the text, not on parsed JSON, because
       *  several log lines print a message exactly when it could not be parsed or was cut short. */
      private static function blankField(text:String, quotedName:String) : String
      {
         var found:int = text.indexOf(quotedName);
         if(found < 0)
         {
            return text;
         }
         var out:String = "";
         var copied:int = 0;
         var at:int = 0;
         while(found >= 0)
         {
            at = skipSpaces(text,found + quotedName.length);
            if(text.charAt(at) == ":")
            {
               at = skipSpaces(text,at + 1);
               out += text.substring(copied,at) + "\"" + ModBridge.REDACTED + "\"";
               at = valueEnd(text,at);
               copied = at;
            }
            found = text.indexOf(quotedName,at);
         }
         return out + text.substring(copied);
      }

      private static function skipSpaces(text:String, at:int) : int
      {
         while(at < text.length && " \t\r\n".indexOf(text.charAt(at)) >= 0)
         {
            at++;
         }
         return at;
      }

      /** Where the JSON value starting at `at` ends. A value cut off part way runs to the end. */
      private static function valueEnd(text:String, at:int) : int
      {
         var first:String = text.charAt(at);
         if(first == "\"")
         {
            return stringEnd(text,at);
         }
         var c:String = null;
         if(first != "{" && first != "[")
         {
            while(at < text.length && ",}] \t\r\n".indexOf(text.charAt(at)) < 0)
            {
               at++;
            }
            return at;
         }
         var depth:int = 0;
         while(at < text.length)
         {
            c = text.charAt(at);
            if(c == "\"")
            {
               at = stringEnd(text,at);
               continue;
            }
            if(c == "{" || c == "[")
            {
               depth++;
            }
            else if(c == "}" || c == "]")
            {
               depth--;
            }
            at++;
            if(depth == 0)
            {
               return at;
            }
         }
         return text.length;
      }

      private static function stringEnd(text:String, at:int) : int
      {
         var c:String = null;
         at++;
         while(at < text.length)
         {
            c = text.charAt(at);
            if(c == "\"")
            {
               return at + 1;
            }
            // A backslash and the character after it belong together: \" does not end the text.
            at += c == "\\" ? 2 : 1;
         }
         return text.length;
      }

      private static function scrubNumbers(text:String) : String
      {
         if(text.indexOf("/") >= 0)
         {
            // The server's session key is 32 characters, each 0-9 or a-f, and is one whole part of
            // the address. A battle's number has 20, so it stays readable.
            text = text.replace(/\/[0-9a-f]{32}(?![0-9a-f])/g,"/[session key]");
         }
         if(text.indexOf("76561") >= 0)
         {
            // A personal Steam ID runs from 76561197960265728 to 76561202255233023.
            text = text.replace(/76561(?:19|20)\d{6}(\d{4})/g,"[Steam ID ending $1]");
         }
         // Two stock lines that print a player's name as plain text: the list of a game state's
         // values, and Steam's answer to "what is this player called".
         if(text.indexOf("OPPONENT_NAME") >= 0 || text.indexOf("GetPersonaName RESULT") >= 0)
         {
            text = text.replace(/(OPPONENT_NAME[^:\r\n]*: |GetPersonaName RESULT )[^\r\n]*/g,"$1[name]");
         }
         return text;
      }

      private static function scrubFolders(text:String) : String
      {
         if(text.indexOf("/") < 0 && text.indexOf("\\") < 0)
         {
            return text;
         }
         if(s_folderPatterns == null)
         {
            prepareFolders();
         }
         var i:int = 0;
         while(i < s_folderPatterns.length)
         {
            text = text.replace(s_folderPatterns[i],s_folderLabels[i]);
            i++;
         }
         // Any other user's folder, and the short form Windows sometimes gives (JEANLU~1). The
         // name runs to the next separator, because a Windows user name may hold spaces.
         return text.replace(/([A-Za-z]:[\\\/]+Users[\\\/]+)[^\\\/\[\]:;|=,+*?<>"\r\n]+/gi,"$1[user]");
      }

      private static function prepareFolders() : void
      {
         s_folderPatterns = [];
         s_folderLabels = [];
         try
         {
            addFolder(File.userDirectory.nativePath,"[user folder]");
            // Usually inside the user folder, and then already covered. Not when Windows keeps
            // the user's settings somewhere else, such as a school's or an office's server.
            addFolder(File.applicationStorageDirectory.nativePath,"[game data folder]");
         }
         catch(e:Error)
         {
            // The general C:\Users rule in scrubFolders still applies.
         }
      }

      /** One folder, in each way the game writes a path: as Windows does, with forward slashes,
       *  as a web address, and with the backslashes doubled inside JSON. File.url is asked too,
       *  because it encodes some characters, such as @, that encodeURI leaves alone. */
      private static function addFolder(path:String, label:String) : void
      {
         if(!path || path.length < 4)
         {
            return;
         }
         var forward:String = path.split("\\").join("/");
         var forms:Array = [path,forward,encodeURI(forward),new File(path).url.replace(/^file:\/+/,""),path.split("\\").join("\\\\")];
         var i:int = 0;
         while(i < forms.length)
         {
            if(forms.indexOf(forms[i]) == i)
            {
               // Letter case is ignored because Windows ignores it: c:\users\x is the same folder.
               s_folderPatterns.push(new RegExp(forms[i].replace(/([\\\^\$\.\*\+\?\(\)\[\]\{\}\|\/])/g,"\\$1"),"gi"));
               s_folderLabels.push(label);
            }
            i++;
         }
      }
   }
}
