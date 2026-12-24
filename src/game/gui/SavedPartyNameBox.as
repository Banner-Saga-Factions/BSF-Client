package game.gui
{
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.FocusEvent;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import flash.ui.Keyboard;
   import game.session.SavedParties;

   /**
    * New (#91): asks for a saved party's name, over a cover that takes every click meant for the screen
    * below. Drawn in the screen's own units, like SavedPartiesPanel.
    *
    * While it is on the stage no key press reaches the game, where Escape leaves this screen. The game's
    * way, turning key groups off, must be undone on every way out; this needs no undoing, because the
    * listener goes when the box does.
    */
   public class SavedPartyNameBox extends Sprite
   {
      private static const BOX_WIDTH:int = 860;

      private static const BOX_HEIGHT:int = 400;

      // Ahead of the game's own key listener on the stage (KeyBinder), which has priority 0.
      private static const KEY_PRIORITY:int = 10000;

      private var input:TextField = new TextField();

      private var hint:TextField = new TextField();

      private var callback:Function;

      private var pressedKey:uint = 0;

      /** callback(name) when the player saves, callback(null) when they cancel. */
      public function SavedPartyNameBox(oldName:String, newButton:Function, screenWidth:int, screenHeight:int, callback:Function)
      {
         super();
         name = "saved_party_name_box";
         this.callback = callback;
         graphics.beginFill(0,0.6);
         graphics.drawRect(0,0,screenWidth,screenHeight);
         graphics.endFill();
         var box:Sprite = new Sprite();
         box.x = (screenWidth - BOX_WIDTH) / 2;
         box.y = (screenHeight - BOX_HEIGHT) / 2;
         box.graphics.lineStyle(4,SavedPartiesPanel.FRAME_COLOR);
         box.graphics.beginFill(SavedPartiesPanel.BACK_COLOR);
         box.graphics.drawRect(0,0,BOX_WIDTH,BOX_HEIGHT);
         box.graphics.endFill();
         addChild(box);
         var title:TextField = new TextField();
         SavedPartiesPanel.style(title,44,SavedPartiesPanel.TITLE_COLOR);
         title.text = "Name this party";
         title.x = (BOX_WIDTH - title.width) / 2;
         title.y = 28;
         box.addChild(title);
         input.name = "party_name";
         input.defaultTextFormat = new TextFormat("_sans",44,0xFFFFFF);
         input.type = "input";
         input.maxChars = SavedParties.MAX_NAME;
         input.border = true;
         input.borderColor = SavedPartiesPanel.FRAME_COLOR;
         input.background = true;
         input.backgroundColor = 0;
         input.x = 50;
         input.y = 112;
         input.width = BOX_WIDTH - 100;
         input.height = 64;
         input.text = oldName;
         box.addChild(input);
         SavedPartiesPanel.style(hint,28,SavedPartiesPanel.BAD_COLOR);
         hint.x = 50;
         hint.y = 190;
         box.addChild(hint);
         addButton(box,newButton("Save",220),BOX_WIDTH / 2 - 240,saveHandler);
         addButton(box,newButton("Cancel",220),BOX_WIDTH / 2 + 20,cancelHandler);
         addEventListener(Event.ADDED_TO_STAGE,addedHandler);
         addEventListener(Event.REMOVED_FROM_STAGE,removedHandler);
         addEventListener(MouseEvent.CLICK,clickHandler);
         addEventListener(FocusEvent.KEY_FOCUS_CHANGE,keyFocusHandler);
      }

      private function addButton(box:Sprite, button:MovieClip, left:Number, handler:Function) : void
      {
         box.addChild(button);
         SavedPartiesPanel.moveTo(button,left,240);
         button.addEventListener(MouseEvent.CLICK,handler);
      }

      private function addedHandler(event:Event) : void
      {
         stage.addEventListener(KeyboardEvent.KEY_DOWN,keyDownHandler,false,KEY_PRIORITY);
         stage.addEventListener(KeyboardEvent.KEY_UP,keyUpHandler,false,KEY_PRIORITY);
         stage.focus = input;
         input.setSelection(0,input.length);
      }

      private function removedHandler(event:Event) : void
      {
         stage.removeEventListener(KeyboardEvent.KEY_DOWN,keyDownHandler);
         stage.removeEventListener(KeyboardEvent.KEY_UP,keyUpHandler);
         if(stage.focus == input)
         {
            stage.focus = null;
         }
      }

      private function keyDownHandler(event:KeyboardEvent) : void
      {
         event.stopImmediatePropagation();
         pressedKey = event.keyCode;
         if(event.keyCode == Keyboard.ESCAPE)
         {
            // As the game's own listener does: otherwise Escape also leaves full screen.
            event.preventDefault();
         }
      }

      // Enter and Escape act when the key comes up. A held key sends more presses, and with the box already
      // closed the next Escape would leave the screen.
      private function keyUpHandler(event:KeyboardEvent) : void
      {
         event.stopImmediatePropagation();
         var pressedHere:Boolean = event.keyCode == pressedKey;
         pressedKey = 0;
         if(pressedHere && event.keyCode == Keyboard.ENTER)
         {
            saveHandler(null);
         }
         else if(pressedHere && event.keyCode == Keyboard.ESCAPE)
         {
            cancelHandler(null);
         }
      }

      // A click beside the text takes the keyboard away from it; give it back.
      private function clickHandler(event:MouseEvent) : void
      {
         if(stage && event.target != input)
         {
            stage.focus = input;
         }
      }

      // Tab would move the keyboard to a unit on the screen below, and the typing would be lost.
      private function keyFocusHandler(event:FocusEvent) : void
      {
         event.preventDefault();
      }

      private function saveHandler(event:MouseEvent) : void
      {
         var cleaned:String = SavedParties.cleanName(input.text);
         if(!cleaned)
         {
            hint.text = "Type a name first.";
            return;
         }
         finish(cleaned);
      }

      private function cancelHandler(event:MouseEvent) : void
      {
         finish(null);
      }

      private function finish(result:String) : void
      {
         if(parent)
         {
            parent.removeChild(this);
         }
         callback(result);
      }
   }
}
