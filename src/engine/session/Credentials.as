package engine.session
{
   import engine.core.logging.ILogger;
   import engine.core.logging.LogPrivacy;
   import flash.events.Event;
   import flash.events.EventDispatcher;

   public class Credentials extends EventDispatcher
   {

      public static const EVENT_COMMITTED:String = "Credentials.EVENT_COMMITTED";

      public static const EVENT_VALIDATION:String = "Credentials.EVENT_VALIDATION";

      public static const EVENT_SESSION:String = "Credentials.EVENT_SESSION";

      private var _vbb_name:String;

      private var _gameServerUrl:String;

      public var offline:Boolean;

      private var _valid:Boolean;

      private var _sessionKey:String;

      public var logger:ILogger;

      public var userId:int;

      public var password:String;

      public var steamId:String;

      public var steamAuthTicketHandle:int;

      public var steamAuthTicket:String;

      public var childNumber:int;

      public var displayName:String;

      public var protocolVersion:int;

      public function Credentials(param1:String, param2:int, param3:String, param4:int, param5:ILogger)
      {
         super();
         this.protocolVersion = param4;
         this._vbb_name = param1;
         this._gameServerUrl = param3;
         this.logger = param5;
         this.childNumber = param2;
      }

      public function commit() : void
      {
         validate();
         if(valid)
         {
            dispatchEvent(new Event("Credentials.EVENT_COMMITTED"));
         }
      }

      public function validate() : void
      {
         valid = checkValidity();
      }

      public function checkValidity() : Boolean
      {
         if(_gameServerUrl)
         {
            if(_vbb_name && password)
            {
               return true;
            }
            if(steamId && steamAuthTicket)
            {
               return true;
            }
            if(sessionKey && userId)
            {
               return true;
            }
         }
         return false;
      }

      public function get valid() : Boolean
      {
         return _valid;
      }

      public function set valid(param1:Boolean) : void
      {
         if(_valid != param1)
         {
            _valid = param1;
            dispatchEvent(new Event("Credentials.EVENT_VALIDATION"));
         }
      }

      public function get vbb_name() : String
      {
         return _vbb_name;
      }

      public function set vbb_name(param1:String) : void
      {
         _vbb_name = param1;
         validate();
      }

      public function get gameServerUrl() : String
      {
         return _gameServerUrl;
      }

      public function set gameServerUrl(param1:String) : void
      {
         _gameServerUrl = param1;
         validate();
      }

      public function get sessionKey() : String
      {
         return _sessionKey;
      }

      public function set sessionKey(param1:String) : void
      {
         if(_sessionKey == param1)
         {
            return;
         }
         _sessionKey = param1;
         // PATCH (#95): the stock line printed both of the player's names and the key itself, which
         // is enough to act as that player until they sign out. The user number stays: it is what
         // two players' logs of one broken battle are matched by (docs/battle-engine.md).
         LogPrivacy.protect(param1,"[session key]");
         logger.info("Credentials.sessionKey " + userId + (param1 ? " received, " + param1.length + " characters" : " cleared"));
         validate();
         dispatchEvent(new Event("Credentials.EVENT_SESSION"));
      }

      public function get urlCred() : String
      {
         return "/" + sessionKey;
      }
   }
}
