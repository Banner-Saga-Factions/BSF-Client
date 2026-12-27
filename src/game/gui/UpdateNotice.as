package game.gui
{
   import engine.core.logging.ILogger;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import game.cfg.GameConfig;
   import game.cfg.SetupVersion;
   import game.cfg.UpdateCheck;
   import game.session.states.TownState;

   /**
    * New (BSF-Client #139): the box that says a newer version is out, at the bottom right above the
    * privacy line. It shows only in the town: on other screens it would cover the roster or a button.
    * Not a dialog, because the game shows only one at a time. Update opens our download page; Later
    * removes the box until the next launch.
    */
   public class UpdateNotice extends Sprite
   {
      private static const PADDING:int = 10;

      private static const BUTTON_PADDING_SIDE:int = 14;

      private static const BUTTON_PADDING:int = 4;

      /** Between the box and the privacy line, or the bottom of the window when that line is closed. */
      private static const GAP:int = 4;

      private static const TEXT_SIZE:int = 18;

      private static const TEXT_COLOR:uint = 0xFFFFFF;

      private static const BOX_FRAME_COLOR:uint = 0x999999;

      private static const HOVER_COLOR:uint = 0xFFDD00;

      private var config:GameConfig;

      private var logger:ILogger;

      private var privacyLine:PrivacyLine;

      private var boxWidth:Number = 0;

      private var boxHeight:Number = 0;

      private var windowWidth:Number = 0;

      private var windowHeight:Number = 0;

      public function UpdateNotice(config:GameConfig, privacyLine:PrivacyLine, version:String)
      {
         super();
         this.config = config;
         this.logger = config.logger;
         this.privacyLine = privacyLine;
         name = "update_notice";
         show("Version " + version + " is out. You have " + SetupVersion.NUMBER + ".",[makeButton("Update",updateClickHandler),makeButton("Later",closeClickHandler)]);
         addEventListener(Event.ENTER_FRAME,enterFrameHandler);
      }

      /** Called when the window changes size. */
      public function place(windowWidth:Number, windowHeight:Number) : void
      {
         this.windowWidth = windowWidth;
         this.windowHeight = windowHeight;
         layOut();
      }

      private function layOut() : void
      {
         var bottom:Number = privacyLine.parent ? privacyLine.y : windowHeight;
         x = PrivacyLine.rightEdge(windowWidth,windowHeight,PrivacyLine.showsScene(config)) - boxWidth;
         y = bottom - GAP - boxHeight;
         visible = showsTown();
      }

      /** The marketplace opens over the town, and the loading page covers it, without a new state. */
      private function showsTown() : Boolean
      {
         if(!config.fsm || !(config.fsm.current is TownState) || !config.pageManager || config.pageManager.loading)
         {
            return false;
         }
         var page:GamePage = config.pageManager.currentPage as GamePage;
         return page && !page.overlay;
      }

      // Every frame, because nothing announces a new screen or a closed privacy line (see PrivacyLine).
      private function enterFrameHandler(event:Event) : void
      {
         layOut();
      }

      /** Fills the box: the text, and the buttons in a row under it on the right. */
      private function show(text:String, buttons:Array) : void
      {
         while(numChildren > 0)
         {
            removeChildAt(0);
         }
         var field:TextField = makeText(text);
         field.x = PADDING;
         field.y = PADDING;
         addChild(field);
         var i:int = 0;
         var button:Sprite = null;
         var row:Number = PADDING * (buttons.length - 1);
         for(i = 0; i < buttons.length; i++)
         {
            row += (buttons[i] as Sprite).width;
         }
         boxWidth = Math.max(field.width,row) + PADDING * 2;
         var left:Number = boxWidth - PADDING - row;
         for(i = 0; i < buttons.length; i++)
         {
            button = buttons[i] as Sprite;
            button.x = left;
            button.y = field.y + field.height + PADDING;
            left += button.width + PADDING;
            addChild(button);
         }
         boxHeight = button.y + button.height + PADDING;
         graphics.clear();
         drawFrame(this,boxWidth,boxHeight,BOX_FRAME_COLOR);
      }

      private function drawFrame(target:Sprite, frameWidth:Number, frameHeight:Number, color:uint) : void
      {
         target.graphics.lineStyle(1,color);
         target.graphics.beginFill(0,0.7);
         target.graphics.drawRect(0,0,frameWidth,frameHeight);
         target.graphics.endFill();
      }

      private function makeText(text:String) : TextField
      {
         var field:TextField = new TextField();
         // "_sans" for the reason given in PrivacyLine.
         field.defaultTextFormat = new TextFormat("_sans",TEXT_SIZE,TEXT_COLOR);
         field.selectable = false;
         field.autoSize = "left";
         field.text = text;
         return field;
      }

      private function makeButton(label:String, clicked:Function) : Sprite
      {
         var button:Sprite = new Sprite();
         var field:TextField = makeText(label);
         field.x = BUTTON_PADDING_SIDE;
         field.y = BUTTON_PADDING;
         button.addChild(field);
         drawFrame(button,field.width + BUTTON_PADDING_SIDE * 2,field.height + BUTTON_PADDING * 2,TEXT_COLOR);
         // As in PrivacyLine: the whole button is the target, and it does not keep the keyboard.
         button.mouseChildren = false;
         button.addEventListener(MouseEvent.CLICK,clicked);
         button.addEventListener(MouseEvent.ROLL_OVER,function(event:MouseEvent):void
         {
            field.textColor = HOVER_COLOR;
         });
         button.addEventListener(MouseEvent.ROLL_OUT,function(event:MouseEvent):void
         {
            field.textColor = TEXT_COLOR;
         });
         return button;
      }

      private function updateClickHandler(event:MouseEvent) : void
      {
         var text:String = "The download page is open in your browser.\nClose the game before you install.";
         if(!UpdateCheck.openDownloadPage(logger))
         {
            text = UpdateCheck.NO_BROWSER;
         }
         show(text,[makeButton("OK",closeClickHandler)]);
         layOut();
      }

      private function closeClickHandler(event:MouseEvent) : void
      {
         logger.info("UpdateNotice closed for this launch");
         removeEventListener(Event.ENTER_FRAME,enterFrameHandler);
         if(parent)
         {
            parent.removeChild(this);
         }
      }
   }
}
