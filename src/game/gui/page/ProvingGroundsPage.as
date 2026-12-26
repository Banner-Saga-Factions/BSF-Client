package game.gui.page
{
   import engine.core.cmd.Cmd;
   import engine.core.cmd.CmdExec;
   import engine.entity.def.EntityIconType;
   import engine.entity.def.IEntityAppearanceDef;
   import engine.entity.def.IEntityDef;
   import engine.resource.AnimClipResource;
   import engine.resource.BitmapResource;
   import engine.resource.MovieClipResource;
   import engine.scene.model.SceneLoader;
   import flash.events.Event;
   import game.cfg.GameConfig;
   import game.gui.GamePage;
   import game.gui.SavedPartiesPanel; // PATCH (#91)
   import game.session.states.GameStateDataEnum;
   import game.session.states.ProvingGroundsState;
   import game.session.states.SceneLoadState;
   import game.session.states.SceneState;
   import game.session.states.TownLoadState;
   import game.session.states.TownState;
   
   public class ProvingGroundsPage extends GamePage implements IGuiProvingGroundsListener
   {
      
      private var gui:IGuiProvingGrounds;
      
      private var cmd_proving_ground_escape:Cmd;
      
      private var apr:MovieClipResource;
      
      private var abilityPopup:IGuiPgAbilityPopup;
      
      // PATCH (#91): the saved parties, and the screen's own button art they are drawn with.
      private var savedParties:SavedPartiesPanel;
      
      private var savedPartiesButton:MovieClipResource;
      
      public function ProvingGroundsPage(param1:GameConfig)
      {
         cmd_proving_ground_escape = new Cmd("proving_ground_escape",cmdEscapeFunc);
         super(param1);
      }
      
      override protected function handleStart() : void
      {
         var _loc4_:int = 0;
         var _loc3_:IEntityDef = null;
         var _loc1_:IEntityAppearanceDef = null;
         loadFullPageMovieClip("pages.swf/assets.proving_grounds");
         apr = getGuiPageResource("pg_ability_popup.swf/assets.ability_popup");
         savedPartiesButton = getGuiPageResource("pages.swf/common_button"); // PATCH (#91)
         _loc4_ = 0;
         while(_loc4_ < config.legend.roster.numEntityDefs)
         {
            _loc3_ = config.legend.roster.getEntityDef(_loc4_);
            _loc1_ = _loc3_.appearance;
            getPageResource(_loc1_.getIconUrl(EntityIconType.PARTY),BitmapResource);
            getPageResource(_loc1_.getIconUrl(EntityIconType.ROSTER),BitmapResource);
            getPageResource(_loc1_.portraitUrl,AnimClipResource);
            _loc4_++;
         }
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc2_.addEventListener("ProvingGroundsState.EVENT_AUTO_NAME",autoNameHandler);
         _loc2_.addEventListener("ProvingGroundsState.EVENT_SHOW_CLASS",showClassHandler);
         autoNameHandler(null);
         showClassHandler(null);
         config.keybinder.bind(false,false,false,27,cmd_proving_ground_escape,"KeyBindGroup.TOWN");
      }
      
      private function showClassHandler(param1:Event) : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         if(gui && _loc2_.show_class_id)
         {
            gui.showPromotionClassId(_loc2_.show_class_id,_loc2_.use_unit_name);
         }
      }
      
      private function autoNameHandler(param1:Event) : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         if(gui)
         {
            gui.autoName = _loc2_.auto_name;
         }
      }
      
      override protected function handleLoaded() : void
      {
         var _loc1_:ProvingGroundsState = null;
         if(apr && apr.ok)
         {
            abilityPopup = apr.movieClip as IGuiPgAbilityPopup;
         }
         if(fullScreenMc && !gui && (!apr || apr.loaded))
         {
            _loc1_ = config.fsm.current as ProvingGroundsState;
            gui = fullScreenMc as IGuiProvingGrounds;
            gui.init(config.gameGuiContext,_loc1_.guiConfig,this,abilityPopup);
            autoNameHandler(null);
            showClassHandler(null);
            // PATCH (#91): last, so that the screen works as before if this fails. Only where a changed party
            // is sent to the server (ProvingGroundsState.partyChangeHandler) and may be changed at all: not in
            // the tutorial, which switches the screen off.
            if(config.factions && !config.accountInfo.tutorial && !_loc1_.guiConfig.disabled)
            {
               savedParties = new SavedPartiesPanel(config,this,fullScreenMc,savedPartiesButton);
            }
         }
      }
      
      public function guiProvingGroundsExit() : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         if(!_loc2_)
         {
            return;
         }
         var _loc1_:SceneLoader = _loc2_.data.getValue(GameStateDataEnum.SCENE_LOADER);
         var _loc3_:Boolean = _loc2_.data.getValue(GameStateDataEnum.SCENE_IS_TOWN);
         if(_loc1_ && _loc1_.scene)
         {
            if(_loc3_)
            {
               config.fsm.transitionTo(TownState,_loc2_.data);
            }
            else
            {
               config.fsm.transitionTo(SceneState,_loc2_.data);
            }
         }
         else if(_loc3_)
         {
            config.fsm.transitionTo(TownLoadState,_loc2_.data);
         }
         else
         {
            config.fsm.transitionTo(SceneLoadState,_loc2_.data);
         }
      }
      
      override public function cleanup() : void
      {
         config.keybinder.unbind(cmd_proving_ground_escape);
         // PATCH (#91)
         if(savedParties)
         {
            savedParties.close();
            savedParties = null;
         }
         super.cleanup();
         if(gui)
         {
            gui.cleanup();
            gui = null;
         }
      }
      
      public function guiProvingGroundsDisplayCharacterDetails(param1:IEntityDef) : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc2_.handleDisplayCharacterDetails(param1);
      }
      
      public function guiProvingGroundsDisplayPromotion(param1:IEntityDef) : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc2_.handleDisplayPromotion(param1);
      }
      
      public function guiProvingGroundsHandlePromotion(param1:IEntityDef) : void
      {
         var _loc2_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc2_.handlePromotion(param1);
      }
      
      public function guiProvingGroundsCloseQuestionPages() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsCloseQuestionPages();
      }
      
      public function guiProvingGroundsQuestionClick() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsQuestionClick();
      }
      
      public function guiProvingGroundsNamingAccept() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsNamingAccept();
      }
      
      public function guiProvingGroundsNamingMode() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsNamingMode();
      }
      
      public function guiProvingGroundsVariationOpened() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsVariationOpened();
      }
      
      public function guiProvingGroundsVariationSelected() : void
      {
         var _loc1_:ProvingGroundsState = config.fsm.current as ProvingGroundsState;
         _loc1_.handleProvingGroundsVariationSelected();
      }
      
      public function cmdEscapeFunc(param1:CmdExec) : void
      {
         var _loc2_:ProvingGroundsState = null;
         if(!config.pageManager.escapeFromMarket())
         {
            _loc2_ = config.fsm.current as ProvingGroundsState;
            if(!_loc2_.guiConfig.disabled)
            {
               guiProvingGroundsExit();
            }
         }
      }
   }
}

