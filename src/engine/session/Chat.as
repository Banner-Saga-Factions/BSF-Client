package engine.session
{
   import engine.core.logging.ILogger;
   import engine.core.logging.LogPrivacy;
   import flash.events.EventDispatcher;
   import tbs.srv.data.FriendsData;

   public class Chat extends EventDispatcher
   {

      public static const GLOBAL_ROOM:String = "global";

      public static const FRIEND_NOTIFICATION_ROOM:String = "friend_notification";

      public static const LOBBY_ROOM_PREFIX:String = "lobby";

      private static const SENT_POLL_MS:int = 500;

      public var session:Session;

      public var rooms:Vector.<String> = new Vector.<String>();

      private var logger:ILogger;

      private var send:ChatSendTxn;

      private var sent:int;

      private var friends:FriendsData;

      public var globalMsgs:Array = [];

      public function Chat(param1:Session, param2:FriendsData, param3:ILogger)
      {
         super();
         this.session = param1;
         this.logger = param3;
         this.friends = param2;
      }

      public function enterRoom(param1:String) : void
      {
         rooms.push(param1);
      }

      public function exitRoom(param1:String) : void
      {
         var _loc2_:int = rooms.indexOf(param1);
         if(_loc2_ >= 0)
         {
            rooms.splice(_loc2_,1);
         }
      }

      public function sendMessage(param1:String, param2:String) : void
      {
         sent = sent + 1;
         session.communicator.setPollTimeRequirement(this,500);
         send = new ChatSendTxn(param1,param2,session.credentials,chatSendHandler,logger);
         send.send(session.communicator);
      }

      public function handleChatMsg(param1:ChatMsg) : void
      {
         // PATCH (#95): the stock line printed who wrote and what they wrote. The room and the
         // length are enough to tell that a line arrived; the server's own lines stay readable.
         logger.info("Chat received: room " + param1.room + ", " + LogPrivacy.chatText(param1.user,param1.username,param1.msg));
         addGlobalMsg(param1);
         dispatchEvent(new ChatEvent(param1));
         sent = sent - 1;
         if(sent <= 0)
         {
            session.communicator.removePollTimeRequirement(this);
         }
         if(param1.user != session.credentials.userId)
         {
            friends.setOnline(param1.user,true);
         }
      }

      private function addGlobalMsg(param1:Object) : void
      {
         var _loc2_:int = 0;
         _loc2_ = 100;
         if(param1.room == "global")
         {
            globalMsgs.push(param1);
            if(globalMsgs.length > _loc2_)
            {
               globalMsgs.splice(0,globalMsgs.length - _loc2_);
            }
         }
      }

      public function handleChatRoomMsg(param1:ChatRoomMsg) : void
      {
         // PATCH (#95): without the player's name, as above.
         logger.info("ChatRoomMsg received: room " + param1.room + ", someone " + (param1.entered ? "entered" : (param1.exited ? "exited" : "???")));
         addGlobalMsg(param1);
         dispatchEvent(new ChatRoomEvent(param1));
      }

      private function chatSendHandler(param1:ChatSendTxn) : void
      {
         send = null;
         if(!param1.success)
         {
            logger.info("Chat Send failed, resending...");
            param1.resend(session.communicator,1000);
         }
      }
   }
}
