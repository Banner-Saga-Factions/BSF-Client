package game.cfg
{
   import engine.core.logging.ILogger;
   import flash.events.Event;
   import flash.events.HTTPStatusEvent;
   import flash.events.IOErrorEvent;
   import flash.events.ProgressEvent;
   import flash.events.SecurityErrorEvent;
   import flash.events.TimerEvent;
   import flash.net.URLLoader;
   import flash.net.URLRequest;
   import flash.net.navigateToURL;
   import flash.utils.Timer;

   /**
    * New (BSF-Client #139): asks the server which version of our setup file is the newest. One question,
    * one answer: the callback gets a version, or null when there is no usable answer.
    *
    * It does not use the game's own network code, because a failure there can raise the network-problem
    * banner. It sends nothing about the player or their version.
    *
    * tests/update-notice.test.js runs this source as JavaScript, as it does SetupVersion.as.
    */
   public class UpdateCheck
   {
      // Fixed in the game: nothing the server says decides which page opens.
      public static const DOWNLOAD_PAGE:String = CommunityServer.ADDRESS + "download";

      public static const NO_BROWSER:String = "Couldn\'t open your browser. The download page is\n" + DOWNLOAD_PAGE;

      private static const TIME_LIMIT_MS:int = 10000;

      private static const MAX_BYTES:int = 64;

      private static const HTTP_OK:int = 200;

      private var config:GameConfig;

      private var logger:ILogger;

      private var callback:Function;

      private var loader:URLLoader;

      private var timer:Timer;

      private var status:int = 0;

      private var finished:Boolean = false;

      public function UpdateCheck(config:GameConfig, callback:Function)
      {
         super();
         this.config = config;
         this.logger = config.logger;
         this.callback = callback;
      }

      public function start() : void
      {
         if(config.options.alwaysOffline || !config.gameServerUrl)
         {
            finish(null,"not asked, because the game has no server");
            return;
         }
         var request:URLRequest = new URLRequest(config.gameServerUrl + "download/version");
         request.followRedirects = false;
         request.manageCookies = false;
         request.useCache = false;
         request.cacheResponse = false;
         request.authenticate = false;
         // Without this the runtime sends its own, which names Windows and the AIR version.
         request.userAgent = "BSF-Client";
         loader = new URLLoader();
         // These stay on after the end, because an error that nobody listens for is an uncaught one.
         loader.addEventListener(HTTPStatusEvent.HTTP_STATUS,statusHandler);
         loader.addEventListener(ProgressEvent.PROGRESS,progressHandler);
         loader.addEventListener(Event.COMPLETE,completeHandler);
         loader.addEventListener(IOErrorEvent.IO_ERROR,errorHandler);
         loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR,errorHandler);
         timer = new Timer(TIME_LIMIT_MS,1);
         timer.addEventListener(TimerEvent.TIMER_COMPLETE,timeHandler);
         timer.start();
         try
         {
            loader.load(request);
         }
         catch(e:Error)
         {
            finish(null,"the question could not be sent");
         }
      }

      /** Drops the answer: the callback is not called. */
      public function cancel() : void
      {
         callback = null;
         finish(null,"cancelled");
      }

      /** Opens our download page in the browser. False when that did not work. */
      public static function openDownloadPage(logger:ILogger) : Boolean
      {
         logger.info("UpdateCheck opening " + DOWNLOAD_PAGE);
         try
         {
            navigateToURL(new URLRequest(DOWNLOAD_PAGE),"_blank");
            return true;
         }
         catch(e:Error)
         {
            logger.error("UpdateCheck could not open the browser: " + e.message);
         }
         return false;
      }

      private function finish(version:String, outcome:String) : void
      {
         if(finished)
         {
            return;
         }
         finished = true;
         if(timer)
         {
            timer.stop();
         }
         if(loader)
         {
            try
            {
               loader.close();
            }
            catch(e:Error)
            {
               // Nothing was open any more.
            }
         }
         logger.info("UpdateCheck: " + outcome);
         if(callback != null)
         {
            callback(version);
         }
      }

      private function statusHandler(event:HTTPStatusEvent) : void
      {
         status = event.status;
      }

      private function progressHandler(event:ProgressEvent) : void
      {
         if(event.bytesLoaded > MAX_BYTES)
         {
            finish(null,"no answer (too long)");
         }
      }

      private function completeHandler(event:Event) : void
      {
         if(finished)
         {
            return;
         }
         var version:String = SetupVersion.clean(loader.data as String);
         if(status != HTTP_OK || !version)
         {
            finish(null,"no answer (status " + status + ", not a version)");
            return;
         }
         finish(version,"the newest version is " + version + ", this is " + SetupVersion.NUMBER);
      }

      private function errorHandler(event:Event) : void
      {
         finish(null,"no answer (status " + status + ", " + event.type + ")");
      }

      private function timeHandler(event:TimerEvent) : void
      {
         finish(null,"no answer (took too long)");
      }
   }
}
