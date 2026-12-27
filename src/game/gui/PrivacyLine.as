package game.gui
{
   import engine.core.logging.ILogger;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import flash.net.URLRequest;
   import flash.net.navigateToURL;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import game.cfg.CommunityServer;
   import game.cfg.GameConfig;
   import game.session.states.SceneState;
   import game.session.states.TownState;

   /**
    * New (BSF-Custom-Server #377): "Privacy policy: <address>" at the bottom right, on every
    * launch until the player closes it. The add-on licence asks for the address to be shown inside
    * the game.
    *
    * GameMainAir adds it above everything else, so it stays readable over the sign-in dialogs. It is
    * a plain line and not a dialog because the game shows only one dialog at a time.
    */
   public class PrivacyLine extends Sprite
   {
      // Fixed in the code because a Steam player gets nothing from the server before signing in.
      public static const ADDRESS:String = CommunityServer.ADDRESS + "privacy";

      private static const BOTTOM_MARGIN:int = 4;

      // No one place is free on every screen, because of two "?" help buttons at the bottom right. In the
      // town and in battles (ScenePage) it is in the corner, at one size whatever the window's. The line
      // goes just left of it.
      private static const CORNER_HELP_WIDTH:int = 84;

      // On the other pages (the proving grounds) it is further in, and grows with the window's height:
      // measured in the game, its left edge is 0.57 of the height right of the middle.
      private static const PAGE_HELP_SHARE:Number = 0.55;

      // A battle's turn order bar runs along the bottom from the left, at one size whatever the window's.
      // These are its size with twelve units, measured in the game. Where the line would reach it, the line
      // goes above it, so it never covers a portrait.
      private static const TURN_BAR_WIDTH:int = 1036;

      private static const TURN_BAR_HEIGHT:int = 104;

      private static const PADDING:int = 4;

      private static const CLOSE_ARM:int = 5;

      private static const TEXT_COLOR:uint = 0xFFFFFF;

      private static const HOVER_COLOR:uint = 0xFFDD00;

      private var config:GameConfig;

      private var logger:ILogger;

      private var link:Sprite = new Sprite();

      private var linkText:TextField = new TextField();

      private var closeMark:Sprite = new Sprite();

      private var lineWidth:Number = 0;

      private var lineHeight:Number = 0;

      private var windowWidth:Number = 0;

      private var windowHeight:Number = 0;

      private var onScene:Boolean = false;

      private var inBattle:Boolean = false;

      public function PrivacyLine(config:GameConfig)
      {
         super();
         this.config = config;
         this.logger = config.logger;
         name = "privacy_line";
         // The game's own fonts are embedded in a form TextField can't use, so naming one gives a
         // substitute. "_sans" is the computer's own plain font, and a web address must be easy to read.
         linkText.defaultTextFormat = new TextFormat("_sans",16,TEXT_COLOR,null,null,true);
         linkText.selectable = false;
         linkText.autoSize = "left";
         linkText.text = "Privacy policy: " + ADDRESS;
         linkText.x = PADDING;
         linkText.y = PADDING;
         link.addChild(linkText);
         lineHeight = linkText.height + PADDING * 2;
         var linkWidth:Number = linkText.width + PADDING * 2;
         drawBackground(link,linkWidth);
         addChild(link);
         closeMark.x = linkWidth;
         drawCloseMark(TEXT_COLOR);
         addChild(closeMark);
         lineWidth = linkWidth + lineHeight;
         // mouseChildren off makes the whole box the target. Not buttonMode: a clicked button keeps
         // the keyboard, and the next Enter or Space would open the browser again.
         link.mouseChildren = false;
         link.addEventListener(MouseEvent.CLICK,linkClickHandler);
         link.addEventListener(MouseEvent.ROLL_OVER,linkOverHandler);
         link.addEventListener(MouseEvent.ROLL_OUT,linkOutHandler);
         closeMark.addEventListener(MouseEvent.CLICK,closeClickHandler);
         closeMark.addEventListener(MouseEvent.ROLL_OVER,closeOverHandler);
         closeMark.addEventListener(MouseEvent.ROLL_OUT,closeOutHandler);
         addEventListener(Event.ENTER_FRAME,enterFrameHandler);
      }

      /** Called when the window changes size. In a narrow window the close mark stays in view. */
      public function place(windowWidth:Number, windowHeight:Number) : void
      {
         this.windowWidth = windowWidth;
         this.windowHeight = windowHeight;
         layOut();
      }

      /** How far right something at the bottom of the window can reach without covering a "?" button.
       *  UpdateNotice uses it too. */
      public static function rightEdge(windowWidth:Number, windowHeight:Number, onScene:Boolean) : Number
      {
         var edge:Number = windowWidth - CORNER_HELP_WIDTH;
         if(!onScene)
         {
            edge = Math.min(edge,windowWidth / 2 + windowHeight * PAGE_HELP_SHARE);
         }
         return edge;
      }

      /** The town or a battle. */
      public static function showsScene(config:GameConfig) : Boolean
      {
         return config.fsm && config.fsm.current is SceneState;
      }

      /** TownState is a SceneState too, without a turn order bar. */
      public static function showsBattle(config:GameConfig) : Boolean
      {
         return showsScene(config) && !(config.fsm.current is TownState);
      }

      private function layOut() : void
      {
         x = rightEdge(windowWidth,windowHeight,onScene) - lineWidth;
         y = windowHeight - lineHeight - BOTTOM_MARGIN;
         if(inBattle && x < TURN_BAR_WIDTH)
         {
            y -= TURN_BAR_HEIGHT;
         }
      }

      // Asks every frame, because the state machine that could announce a new screen does not exist yet
      // when this line is made. It moves only when the answer changes.
      private function enterFrameHandler(event:Event) : void
      {
         var nowOnScene:Boolean = showsScene(config);
         var nowInBattle:Boolean = showsBattle(config);
         if(nowOnScene != onScene || nowInBattle != inBattle)
         {
            onScene = nowOnScene;
            inBattle = nowInBattle;
            layOut();
         }
      }

      private function drawBackground(target:Sprite, boxWidth:Number) : void
      {
         target.graphics.beginFill(0,0.7);
         target.graphics.drawRect(0,0,boxWidth,lineHeight);
         target.graphics.endFill();
      }

      private function drawCloseMark(color:uint) : void
      {
         var middle:Number = lineHeight / 2;
         closeMark.graphics.clear();
         drawBackground(closeMark,lineHeight);
         closeMark.graphics.lineStyle(2,color);
         closeMark.graphics.moveTo(middle - CLOSE_ARM,middle - CLOSE_ARM);
         closeMark.graphics.lineTo(middle + CLOSE_ARM,middle + CLOSE_ARM);
         closeMark.graphics.moveTo(middle + CLOSE_ARM,middle - CLOSE_ARM);
         closeMark.graphics.lineTo(middle - CLOSE_ARM,middle + CLOSE_ARM);
         closeMark.graphics.lineStyle();
      }

      private function linkClickHandler(event:MouseEvent) : void
      {
         logger.info("PrivacyLine opening " + ADDRESS);
         try
         {
            navigateToURL(new URLRequest(ADDRESS),"_blank");
         }
         catch(e:Error)
         {
            logger.error("PrivacyLine could not open the browser: " + e.message);
         }
      }

      private function closeClickHandler(event:MouseEvent) : void
      {
         logger.info("PrivacyLine closed for this launch");
         removeEventListener(Event.ENTER_FRAME,enterFrameHandler);
         if(parent)
         {
            parent.removeChild(this);
         }
      }

      private function linkOverHandler(event:MouseEvent) : void
      {
         linkText.textColor = HOVER_COLOR;
      }

      private function linkOutHandler(event:MouseEvent) : void
      {
         linkText.textColor = TEXT_COLOR;
      }

      private function closeOverHandler(event:MouseEvent) : void
      {
         drawCloseMark(HOVER_COLOR);
      }

      private function closeOutHandler(event:MouseEvent) : void
      {
         drawCloseMark(TEXT_COLOR);
      }
   }
}
