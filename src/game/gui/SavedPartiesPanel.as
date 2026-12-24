package game.gui
{
   import engine.core.http.HttpJsonAction;
   import engine.entity.def.IEntityDef;
   import engine.entity.def.PartyDef;
   import engine.resource.MovieClipResource;
   import flash.display.DisplayObject;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import game.cfg.GameConfig;
   import game.session.SavedParties;
   import game.session.actions.DeletePartyTxn;
   import game.session.actions.SavePartyTxn;
   import game.session.actions.SavedPartiesFetchTxn;

   /**
    * New (#91): five named parties the player can save, load and delete, beside the roster on the Proving
    * Grounds screen. ProvingGroundsPage makes it and calls close() when the screen goes.
    *
    * It lies directly above the roster inside the screen's own art, so it scales with it, and the help
    * pages still cover it. All sizes are in that art's units (2731 x 1536). It shows only while the roster
    * does: the same screen also holds a unit's details.
    *
    * Load sends no request of its own. Changing the party makes ProvingGroundsState send the usual one.
    */
   public class SavedPartiesPanel extends Sprite
   {
      public static const FRAME_COLOR:uint = 0x7F8A94;

      public static const BACK_COLOR:uint = 0x14181F;

      public static const TITLE_COLOR:uint = 0xF3DDB0;

      public static const BAD_COLOR:uint = 0xFFA894;

      private static const NEWS_COLOR:uint = 0xC9E2F5;

      private static const EMPTY_COLOR:uint = 0x9AA5AF;

      private static const SCREEN_WIDTH:int = 2731;

      private static const SCREEN_HEIGHT:int = 1536;

      private static const PANEL_WIDTH:int = 372;

      private static const PANEL_TOP:int = 535;

      private static const PADDING:int = 14;

      private static const ROWS_TOP:int = 60;

      private static const ROW_HEIGHT:int = 126;

      private static const NEWS_TOP:int = 694;

      private static const PANEL_HEIGHT:int = 804;

      private static const BUTTON_WIDTH:int = 112;

      // Where the roster's leftmost unit begins. From a 16:10 window up, the space left of it holds the panel.
      private static const ROSTER_LEFT:int = 528;

      // The button that opens the panel in a squarer window, in the gap below "Limits".
      private static const TOGGLE_TOP:int = 432;

      private static const TOGGLE_WIDTH:int = 160;

      private var config:GameConfig;

      private var page:DisplayObject;

      private var screen:MovieClip;

      // The screen's GuiRoster. Untyped on purpose: the class lives in pages.swf, and naming it here would
      // compile a second copy into the game.
      private var roster:Object;

      private var buttonArt:MovieClipResource;

      private var box:Sprite = new Sprite();

      private var toggle:MovieClip;

      private var rows:Array = [];

      private var news:TextField = new TextField();

      // One entry per slot, null for an empty one (SavedParties.fromReply). Null: not known yet.
      private var slots:Array;

      // The request under way. Clicks do nothing until its answer comes.
      private var txn:HttpJsonAction;

      private var dialog:IGuiDialog;

      private var nameBox:SavedPartyNameBox;

      private var windowLeft:Number = -1;

      private var openedByHand:Boolean = false;

      public function SavedPartiesPanel(config:GameConfig, page:DisplayObject, screen:MovieClip, buttonArt:MovieClipResource)
      {
         super();
         name = "saved_parties";
         this.config = config;
         this.page = page;
         this.screen = screen;
         this.buttonArt = buttonArt;
         roster = Object(screen).rosterComponent;
         draw();
         screen.addChildAt(this,screen.getChildIndex(roster as DisplayObject) + 1);
         addEventListener(Event.ENTER_FRAME,enterFrameHandler);
         enterFrameHandler(null);
         refresh();
         fetch(null);
      }

      /** The screen is going. An answer that is still to come is dropped. */
      public function close() : void
      {
         removeEventListener(Event.ENTER_FRAME,enterFrameHandler);
         if(txn)
         {
            txn.abort();
            txn = null;
         }
         if(nameBox && nameBox.parent)
         {
            nameBox.parent.removeChild(nameBox);
         }
         nameBox = null;
         if(dialog)
         {
            dialog.closeDialog(null);
         }
         if(parent)
         {
            parent.removeChild(this);
         }
      }

      // ---------------------------------------------------------------- drawing

      /** Text in the computer's own plain font: a party's name may hold letters the game's fonts lack. */
      public static function style(field:TextField, size:int, color:uint) : void
      {
         field.defaultTextFormat = new TextFormat("_sans",size,color);
         field.selectable = false;
         field.mouseEnabled = false;
         field.autoSize = "left";
      }

      /** Moves art by its drawn edges: a button's drawing does not begin at its own zero point. */
      public static function moveTo(art:DisplayObject, left:Number, top:Number) : void
      {
         var bounds:Rectangle = art.getBounds(art.parent);
         art.x += left - bounds.x;
         art.y += top - bounds.y;
      }

      // The art's lettering is sized for two lines of text; a single short word can be larger.
      private function newButton(label:String, buttonWidth:Number) : MovieClip
      {
         var button:MovieClip = buttonArt.movieClip;
         button.name = "button_" + label.toLowerCase().replace(" ","_");
         button.scaleX = button.scaleY = buttonWidth / button.getBounds(button).width;
         button.context = config.gameGuiContext;
         var twoLines:Boolean = label.indexOf(" ") > 0;
         button.buttonText = twoLines ? label : "<font size=\"48\">" + label + "</font>";
         button.scaleTextToFit = !twoLines;
         return button;
      }

      private function draw() : void
      {
         box.name = "box";
         box.graphics.lineStyle(3,FRAME_COLOR);
         box.graphics.beginFill(BACK_COLOR,0.9);
         box.graphics.drawRect(0,0,PANEL_WIDTH,PANEL_HEIGHT);
         box.graphics.endFill();
         box.y = PANEL_TOP;
         addChild(box);
         var title:TextField = new TextField();
         style(title,34,TITLE_COLOR);
         title.text = "Saved parties";
         title.x = PADDING;
         title.y = 8;
         box.addChild(title);
         for(var slot:int = 0; slot < SavedParties.SLOTS; slot++)
         {
            rows.push(drawRow(slot));
         }
         style(news,26,NEWS_COLOR);
         news.name = "news";
         news.autoSize = "none";
         news.multiline = true;
         news.wordWrap = true;
         news.x = PADDING;
         news.y = NEWS_TOP;
         news.width = PANEL_WIDTH - PADDING * 2;
         news.height = PANEL_HEIGHT - NEWS_TOP - 4;
         news.addEventListener(MouseEvent.CLICK,newsClickHandler);
         box.addChild(news);
         toggle = newButton("Saved parties",TOGGLE_WIDTH);
         toggle.addEventListener(MouseEvent.CLICK,toggleClickHandler);
         addChild(toggle);
      }

      private function drawRow(slot:int) : Object
      {
         var row:Sprite = new Sprite();
         row.name = "slot_" + slot;
         row.x = PADDING;
         row.y = ROWS_TOP + slot * ROW_HEIGHT;
         row.graphics.lineStyle(2,FRAME_COLOR,0.5);
         row.graphics.lineTo(PANEL_WIDTH - PADDING * 2,0);
         box.addChild(row);
         var label:TextField = new TextField();
         style(label,28,0xFFFFFF);
         label.y = 5;
         row.addChild(label);
         var power:TextField = new TextField();
         style(power,26,TITLE_COLOR);
         power.y = 7;
         row.addChild(power);
         return {
            "label":label,
            "power":power,
            "load":rowButton(row,"Load",0,slot,loadParty),
            "save":rowButton(row,"Save",1,slot,askToSave),
            "remove":rowButton(row,"Delete",2,slot,askToDelete)
         };
      }

      private function rowButton(row:Sprite, label:String, place:int, slot:int, action:Function) : MovieClip
      {
         var button:MovieClip = newButton(label,BUTTON_WIDTH);
         row.addChild(button);
         moveTo(button,place * (BUTTON_WIDTH + 4),46);
         button.addEventListener(MouseEvent.CLICK,function(event:MouseEvent):void
         {
            if(!txn && !nameBox)
            {
               action(slot);
            }
         });
         return button;
      }

      /** Draws the slots again. Power is worked out here, so that it follows a promotion on this screen. */
      private function refresh() : void
      {
         for(var slot:int = 0; slot < rows.length; slot++)
         {
            var row:Object = rows[slot];
            var saved:Object = slots ? slots[slot] : null;
            var power:TextField = row.power;
            power.text = saved ? "Power " + powerOf(saved) : "";
            power.x = PANEL_WIDTH - PADDING * 2 - power.width;
            var label:TextField = row.label;
            label.textColor = saved ? 0xFFFFFF : EMPTY_COLOR;
            fitText(label,saved ? saved.name : (slots ? "empty" : "..."),power.x - 6);
            row.load.visible = saved != null;
            row.save.visible = slots != null;
            row.remove.visible = saved != null;
         }
      }

      private function fitText(field:TextField, text:String, room:Number) : void
      {
         field.text = text;
         while(field.width > room && text.length > 1)
         {
            text = text.substr(0,text.length - 1);
            field.text = text + "...";
         }
      }

      private function say(text:String, color:uint) : void
      {
         news.textColor = color;
         news.text = text;
         // The line can be clicked only when it offers to ask the server again.
         news.mouseEnabled = slots == null && !txn;
      }

      private function enterFrameHandler(event:Event) : void
      {
         if(visible != roster.visible)
         {
            visible = roster.visible;
            refresh();
         }
         if(!stage)
         {
            return;
         }
         // A narrow window cuts the sides off the screen's art.
         var left:Number = Math.max(0,screen.globalToLocal(page.localToGlobal(new Point(0,0))).x);
         if(Math.abs(left - windowLeft) > 0.5)
         {
            windowLeft = left;
            layOut();
         }
      }

      private function layOut() : void
      {
         var spare:Number = ROSTER_LEFT - windowLeft - PANEL_WIDTH;
         var fits:Boolean = spare >= 12;
         box.x = windowLeft + (fits ? spare / 2 : 8);
         box.visible = fits || openedByHand;
         toggle.visible = !fits;
         moveTo(toggle,windowLeft + 8,TOGGLE_TOP);
      }

      private function toggleClickHandler(event:MouseEvent) : void
      {
         openedByHand = !openedByHand;
         layOut();
      }

      private function newsClickHandler(event:MouseEvent) : void
      {
         if(!txn && !slots)
         {
            fetch(null);
         }
      }

      // ---------------------------------------------------------------- the server

      private function send(request:HttpJsonAction, text:String) : void
      {
         txn = request;
         say(text,NEWS_COLOR);
         request.send(config.fsm.communicator);
      }

      /** Asks for the list. failure: what just went wrong, to show once the list is in, or null. */
      private function fetch(failure:String) : void
      {
         send(new SavedPartiesFetchTxn(config.fsm.credentials,function(answer:HttpJsonAction):void
         {
            txn = null;
            slots = answer.success ? SavedParties.fromReply(answer.jsonObject) : null;
            refresh();
            if(!slots)
            {
               say((failure ? failure + " " : "") + "Couldn't get your saved parties. Click here to try again.",BAD_COLOR);
            }
            else
            {
               say(failure ? failure : "",BAD_COLOR);
            }
         },config.logger),"Getting your saved parties...");
      }

      private function rosterIds() : Array
      {
         var ids:Array = [];
         for(var i:int = 0; i < config.legend.roster.numEntityDefs; i++)
         {
            ids.push(config.legend.roster.getEntityDef(i).id);
         }
         return ids;
      }

      private function powerOf(saved:Object) : int
      {
         var power:int = 0;
         for each(var id:String in SavedParties.unitsToLoad(saved,rosterIds()))
         {
            var unit:IEntityDef = config.legend.roster.getEntityDefById(id);
            power += unit.power;
         }
         return power;
      }

      // ---------------------------------------------------------------- load

      private function loadParty(slot:int) : void
      {
         var saved:Object = slots[slot];
         var shownName:String = SavedParties.escapeHtml(saved.name);
         var ids:Array = SavedParties.unitsToLoad(saved,rosterIds());
         if(ids.length == 0)
         {
            tell("Party not loaded","You no longer have any of the units in \"" + shownName + "\".");
            return;
         }
         var party:Vector.<String> = Vector.<String>(ids);
         // The roster never lets a party over a class limit be put together, but a promotion can make one,
         // and it can then be saved. Tried on a copy nobody listens to, with the great hall's own check.
         var trial:PartyDef = new PartyDef(config.legend.roster);
         trial.reset(party);
         var tooMany:String = trial.partyLimitsExceeded;
         if(tooMany)
         {
            tell("Party not loaded","\"" + shownName + "\" has more units of one kind than a party may have: " + tooMany + ".");
            return;
         }
         config.legend.party.reset(party);
         // The screen does not notice a party it did not change itself. Same rows as now, not the first ones.
         var chits:Object = roster.getChildByName("chitGroup");
         roster.updateParty();
         roster.fillRows(chits.activeChitIndex * config.statCosts.roster_slots_per_row);
         say("Loaded \"" + saved.name + "\".",NEWS_COLOR);
         var lost:int = saved.party.length - ids.length;
         if(lost > 0)
         {
            tell("Party loaded",(lost == 1 ? "1 unit was" : lost + " units were") + " left out of \"" + shownName + "\", because you no longer have " + (lost == 1 ? "it." : "them."));
         }
      }

      // ---------------------------------------------------------------- save and delete

      private function askToSave(slot:int) : void
      {
         if(config.legend.party.numMembers == 0)
         {
            say("Your party is empty. Add a unit first.",BAD_COLOR);
            return;
         }
         var saved:Object = slots[slot];
         if(!saved)
         {
            askName(slot,"Party " + (slot + 1));
            return;
         }
         ask("Replace this party?","\"" + SavedParties.escapeHtml(saved.name) + "\" will be replaced by your current party.","Replace",function():void
         {
            askName(slot,saved.name);
         });
      }

      private function askName(slot:int, oldName:String) : void
      {
         nameBox = new SavedPartyNameBox(oldName,newButton,SCREEN_WIDTH,SCREEN_HEIGHT,function(partyName:String):void
         {
            nameBox = null;
            if(partyName)
            {
               save(slot,partyName);
            }
         });
         screen.addChild(nameBox);
      }

      private function save(slot:int, partyName:String) : void
      {
         var ids:Array = [];
         for each(var id:String in config.legend.party.copyMemberIds)
         {
            ids.push(id);
         }
         send(new SavePartyTxn(config.fsm.credentials,function(answer:HttpJsonAction):void
         {
            txn = null;
            if(!answer.success)
            {
               // The save may have happened with only its answer lost, so ask what is stored.
               fetch("Saving failed.");
               return;
            }
            slots[slot] = {
               "name":partyName,
               "party":ids,
               "missing":[]
            };
            refresh();
            say("Saved \"" + partyName + "\".",NEWS_COLOR);
         },config.logger,slot,partyName,ids),"Saving...");
      }

      private function askToDelete(slot:int) : void
      {
         var saved:Object = slots[slot];
         ask("Delete this party?","\"" + SavedParties.escapeHtml(saved.name) + "\" will be deleted. Your units stay.","Delete",function():void
         {
            send(new DeletePartyTxn(config.fsm.credentials,function(answer:HttpJsonAction):void
            {
               txn = null;
               if(!answer.success)
               {
                  fetch("Deleting failed.");
                  return;
               }
               slots[slot] = null;
               refresh();
               say("Deleted \"" + saved.name + "\".",NEWS_COLOR);
            },config.logger,slot),"Deleting...");
         });
      }

      // ---------------------------------------------------------------- the game's dialogs

      private function tell(title:String, body:String) : void
      {
         dialog = config.gameGuiContext.createDialog();
         dialog.openDialog(title,body,"OK",dialogClosed);
      }

      private function ask(title:String, body:String, yes:String, action:Function) : void
      {
         dialog = config.gameGuiContext.createDialog();
         dialog.openTwoBtnDialog(title,body,yes,"Cancel",function(button:String):void
         {
            dialogClosed(button);
            if(button == yes)
            {
               action();
            }
         });
      }

      private function dialogClosed(button:String) : void
      {
         dialog = null;
      }
   }
}
