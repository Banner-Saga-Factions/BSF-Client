package game.gui
{
   import engine.core.logging.ILogger;
   import flash.display.Sprite;
   import flash.events.MouseEvent;
   import flash.net.URLRequest;
   import flash.net.navigateToURL;
   import flash.text.TextField;
   import flash.text.TextFormat;

   /**
    * New (BSF-Custom-Server #377): "Privacy policy: <address>" in the bottom-right corner, on every
    * launch until the player closes it. The add-on licence asks for the address to be shown inside
    * the game.
    *
    * GameMainAir adds it above everything else, so it stays readable over the sign-in dialogs. It is
    * a plain line and not a dialog because the game shows only one dialog at a time.
    */
   public class PrivacyLine extends Sprite
   {
      // Fixed here because a Steam player gets nothing from the server before signing in.
      public static const ADDRESS:String = "https://bsf-server.duckdns.org/privacy";

      private static const MARGIN:int = 4;

      private static const PADDING:int = 4;

      private static const CLOSE_ARM:int = 5;

      private static const TEXT_COLOR:uint = 0xFFFFFF;

      private static const HOVER_COLOR:uint = 0xFFDD00;

      private var logger:ILogger;

      private var link:Sprite = new Sprite();

      private var linkText:TextField = new TextField();

      private var closeMark:Sprite = new Sprite();

      private var lineWidth:Number = 0;

      private var lineHeight:Number = 0;

      public function PrivacyLine(logger:ILogger)
      {
         super();
         this.logger = logger;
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
      }

      /** Bottom-right corner. In a window too narrow for the line, the close mark stays in view. */
      public function place(windowWidth:Number, windowHeight:Number) : void
      {
         x = windowWidth - lineWidth - MARGIN;
         y = windowHeight - lineHeight - MARGIN;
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
