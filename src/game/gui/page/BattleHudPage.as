package game.gui.page
{
   import engine.ability.IAbilityDef;
   import engine.ability.IAbilityDefLevel;
   import engine.battle.ability.def.BattleAbilityDef;
   import engine.battle.ability.def.BattleAbilityDefLevels;
   import engine.battle.ability.def.BattleAbilityTag;
   import engine.battle.ability.def.BattleAbilityTargetRule;
   import engine.battle.ability.model.BattleAbility;
   import engine.battle.ability.model.StatChangeData;
   import engine.battle.board.BattleBoardEvent;
   import engine.battle.board.model.BattleBoard;
   import engine.battle.board.model.BattlePartyType;
   import engine.battle.board.model.IBattleEntity;
   import engine.battle.board.view.BattleBoardView;
   import engine.battle.entity.model.BattleEntity;
   import engine.battle.fsm.BattleFsm;
   import engine.battle.fsm.BattleFsmEvent;
   import engine.battle.fsm.BattleMoveEvent;
   import engine.battle.fsm.BattleTurn;
   import engine.battle.fsm.BattleTurnEvent;
   import engine.battle.fsm.BattleTurnOrderEvent;
   import engine.battle.fsm.state.BattleStateDeploy;
   import engine.battle.fsm.state.BattleStateTurnBase;
   import engine.battle.sim.BattleParty;
   import engine.battle.sim.IBattleParty;
   import engine.core.cmd.Cmd;
   import engine.core.cmd.CmdExec;
   import engine.core.fsm.FsmEvent;
   import engine.core.render.Camera;
   import engine.entity.model.IEntity;
   import engine.math.MathUtil;
   import engine.scene.view.SceneView;
   import engine.sound.view.ISound;
   import engine.stat.def.StatType;
   import engine.tile.Tile;
   import engine.tile.def.TileLocation;
   import flash.errors.IllegalOperationError;
   import flash.events.Event;
   import flash.events.TimerEvent;
   import flash.geom.Point;
   import flash.utils.Timer;
   import game.cfg.GameConfig;
   import game.gui.GamePage;
   import game.gui.HornHelper;
   import game.gui.IGuiChat;
   import game.gui.InfoBarHelper;
   import game.gui.battle.IGuiAbilityPopupListener;
   import game.gui.battle.IGuiBattleHudListener;
   import game.gui.battle.IGuiInitiativeListener;
   import game.gui.battle.IGuiMovePopupListener;
   import game.gui.battle.IGuiOptionsListener;
   import game.gui.battle.IGuiPopupListener;
   import game.session.states.SceneState;
   
   public class BattleHudPage extends GamePage implements IGuiPopupListener, IGuiInitiativeListener, IGuiOptionsListener, IGuiBattleHudListener, IGuiMovePopupListener, IGuiAbilityPopupListener
   {
      
      private var _board:BattleBoard;
      
      private var _view:BattleBoardView;
      
      private var _fsm:BattleFsm;
      
      private var _chat:IGuiChat;
      
      private var timerChecker:Timer = new Timer(100,0);
      
      private var camera:Camera;
      
      private var parties:Vector.<BattleParty> = new Vector.<BattleParty>();
      
      private var partyMembers:Vector.<IBattleEntity> = new Vector.<IBattleEntity>();
      
      private var cmd_toggle_hud:Cmd;
      
      private var cmd_killall:Cmd;
      
      private var cmd_killtarget:Cmd;
      
      private var cmd_battle_hud_escape:Cmd;
      
      private var cmd_toggle_info:Cmd;
      
      private var cmd_move:Cmd;
      
      private var cmd_esc:Cmd;
      
      private var cmd_ability:Cmd;
      
      private var cmd_attack:Cmd;
      
      private var cmd_end_turn:Cmd;
      
      private var cmd_use_horn:Cmd;
      
      private var cmd_ready:Cmd;
      
      private var infoBarHelper:InfoBarHelper;
      
      private var hornHelper:HornHelper;
      
      public var popupEnemyHelper:PopupEnemyHelper;
      
      public var popupSelfHelper:PopupSelfHelper;
      
      private var _turn:BattleTurn;
      
      private var _abilityCommitted:Boolean;
      
      public var battleHudPageLoadHelper:BattleHudPageLoadHelper;
      
      private var _sceneView:SceneView;
      
      private var selfPopupLastClicked:Boolean = false;
      
      private var interactFromInitiative:Boolean = false;
      
      private var deployTimeoutSoundPlayed:Boolean;
      
      private const END_TURN_SOUND_TIME_MS:int = 10500;
      
      private var turnPlayedTimeout:BattleTurn;
      
      private var end_turn_timer_sound:ISound;
      
      private var _questionMarkHelpEnabled:Boolean;
      
      public function BattleHudPage(param1:GameConfig, param2:BattleBoard, param3:BattleBoardView, param4:SceneView)
      {
         cmd_toggle_hud = new Cmd("toggle_hud",cmdFuncToggleHud);
         cmd_killall = new Cmd("killall",cmdFuncKillall);
         cmd_killtarget = new Cmd("killtarget",cmdFuncKillTarget);
         cmd_battle_hud_escape = new Cmd("battle_hud_escape",cmdEscapeFunc);
         cmd_toggle_info = new Cmd("toggle_info",toggleInfoFunc);
         cmd_move = new Cmd("move",moveModeHotKey);
         cmd_esc = new Cmd("move",moveModeHotKey);
         cmd_ability = new Cmd("ability",abilityModeHotKey);
         cmd_attack = new Cmd("attack",attackModeHotKey);
         cmd_end_turn = new Cmd("end_turn",endTurnHotKey);
         cmd_use_horn = new Cmd("use_horn",useHornHotKey);
         cmd_ready = new Cmd("ready",cmdFuncReady);
         super(param1);
         battleHudPageLoadHelper = new BattleHudPageLoadHelper(this,param1);
         this.view = param3;
         this._sceneView = param4;
         this.infoBarHelper = new InfoBarHelper(this);
         this.hornHelper = new HornHelper(this);
         this.board = param2;
         mouseEnabled = false;
         mouseChildren = true;
         timerChecker.addEventListener("timer",timerHandler);
         timerChecker.start();
         checkPopupHelper();
         resizeHandler();
         param1.keybinder.bind(true,false,true,72,cmd_toggle_hud,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,27,cmd_battle_hud_escape,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,9,cmd_toggle_info,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,49,cmd_move,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,50,cmd_ability,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,51,cmd_attack,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,52,cmd_end_turn,"KeyBindGroup.COMBAT");
         param1.keybinder.bind(false,false,false,48,cmd_use_horn,"KeyBindGroup.COMBAT");
         if(param1.saga)
         {
            param1.keybinder.bind(true,false,true,75,cmd_killall,"KeyBindGroup.COMBAT");
            param1.keybinder.bind(true,false,true,74,cmd_killtarget,"KeyBindGroup.COMBAT");
            param1.keybinder.bind(false,false,false,32,cmd_ready,"KeyBindGroup.COMBAT");
         }
         updateInfoOnEvent(null);
      }
      
      public static function calculateRemainingTurnMaxStars(param1:BattleTurn) : int
      {
         var _loc2_:* = null;
         if(!param1 || !param1.entity || !param1.move)
         {
            return 0;
         }
         var _loc4_:int = int(param1.entity.stats.getValue(StatType.EXERTION));
         var _loc3_:int = int(param1.entity.stats.getValue(StatType.WILLPOWER));
         return int(Math.min(_loc4_,_loc3_));
      }
      
      override public function cleanup() : void
      {
         board = null;
         timerChecker.stop();
         if(battleHudPageLoadHelper.guihud)
         {
            removeChild(battleHudPageLoadHelper.guihud.movieClip);
            battleHudPageLoadHelper.guihud.cleanup();
            battleHudPageLoadHelper.guihud = null;
         }
         turn = null;
         config.keybinder.unbind(cmd_toggle_hud);
         config.keybinder.unbind(cmd_battle_hud_escape);
         config.keybinder.unbind(cmd_toggle_info);
         config.keybinder.unbind(cmd_move);
         config.keybinder.unbind(cmd_ability);
         config.keybinder.unbind(cmd_attack);
         config.keybinder.unbind(cmd_end_turn);
         config.keybinder.unbind(cmd_use_horn);
         config.keybinder.unbind(cmd_killall);
         config.keybinder.unbind(cmd_killtarget);
         config.keybinder.unbind(cmd_ready);
         hornHelper.cleanup();
      }
      
      public function set battleChat(param1:IGuiChat) : void
      {
         _chat = param1;
         dispatchEvent(new BattleHudPageEvent("BattleHudPageEvent.CHAT_ENABLED"));
      }
      
      private function moveModeHotKey(param1:CmdExec) : void
      {
         if(!turn || turn.committed || !turn.entity.playerControlled || config.accountInfo.tutorial)
         {
            return;
         }
         popupEnemyHelper.setupPopup(null);
         popupSelfHelper.setupPopup(null);
         turn.attackMode = false;
         turn.ability = null;
         fsm.setInteractNoEvent(null);
         selfPopupLastClicked = false;
         selfMoveSelect();
      }
      
      private function abilityModeHotKey(param1:CmdExec) : void
      {
         var _loc2_:IAbilityDefLevel = null;
         if(!turn || turn.committed || !turn.entity.playerControlled || config.accountInfo.tutorial)
         {
            return;
         }
         popupEnemyHelper.setupPopup(null);
         popupSelfHelper.setupPopup(null);
         turn.attackMode = false;
         selfPopupLastClicked = false;
         fsm.setInteractNoEvent(turn.entity);
         var _loc3_:BattleAbilityDefLevels = turn.entity.def.actives as BattleAbilityDefLevels;
         _loc2_ = _loc3_.getFirstAbilityByTag(BattleAbilityTag.SPECIAL);
         if(_loc2_)
         {
            selfAbilitySelect(_loc2_.id);
         }
         if(!turn.move.committed)
         {
            turn.move.reset(turn.move.first);
         }
      }
      
      private function attackModeHotKey(param1:CmdExec) : void
      {
         if(!turn || turn.committed || !turn.entity.playerControlled || config.accountInfo.tutorial)
         {
            return;
         }
         popupEnemyHelper.setupPopup(null);
         popupSelfHelper.setupPopup(null);
         if(!turn.move.committed)
         {
            turn.move.reset(turn.move.first);
         }
         turn.ability = null;
         fsm.setInteractNoEvent(turn.entity);
         selfAttackSelect();
         selfPopupLastClicked = false;
      }
      
      private function useHornHotKey(param1:CmdExec) : void
      {
         guiHornUse();
      }
      
      private function cmdFuncReady(param1:CmdExec) : void
      {
         guiBattleHudDeployReady();
      }
      
      private function endTurnHotKey(param1:CmdExec) : void
      {
         if(!turn || turn.committed || !turn.entity.playerControlled || config.accountInfo.tutorial)
         {
            return;
         }
         if(!turn.move.committed)
         {
            turn.move.reset(turn.entity.tile);
         }
         turn.attackMode = false;
         selfPopupLastClicked = false;
         turn.ability = null;
         fsm.setInteractNoEvent(turn.entity);
         popupSelfHelper.selectEndTurn(turn);
      }
      
      public function guiHornUse() : void
      {
         hornHelper.useHorn();
      }
      
      private function cmdFuncToggleHud(param1:CmdExec) : void
      {
         this.visible = !this.visible;
      }
      
      private function cmdFuncKillall(param1:CmdExec) : void
      {
         if(config.runMode.developer)
         {
         }
         fsm.killall();
      }
      
      private function cmdFuncKillTarget(param1:CmdExec) : void
      {
         if(config.runMode.developer)
         {
         }
         if(fsm)
         {
            fsm.killTarget();
         }
      }
      
      private function cmdEscapeFunc(param1:CmdExec) : void
      {
         var _loc2_:SceneState = config.fsm.current as SceneState;
         if(!_loc2_.escapeEnabled)
         {
            return;
         }
         if(fsm.interact)
         {
            fsm.interact = null;
            return;
         }
         if(fsm.turn && fsm.turn.move && !fsm.turn.move.committed)
         {
            if(fsm.turn.move.wayPointSteps > 1)
            {
               fsm.turn.move.reset(fsm.turn.move.first);
               return;
            }
         }
      }
      
      public function get fsm() : BattleFsm
      {
         return _fsm;
      }
      
      public function get view() : BattleBoardView
      {
         return _view;
      }
      
      public function set view(param1:BattleBoardView) : void
      {
         _view = param1;
         checkPopupHelper();
      }
      
      private function checkDeploymentInitiative() : void
      {
         var _loc1_:IBattleParty = null;
         if(fsm && board && fsm.currentClass == BattleStateDeploy)
         {
            _loc1_ = board.getPartyById(fsm.session.credentials.userId.toString());
            battleHudPageLoadHelper.setInitiativeEntities(_loc1_.getAllMembers(null),true);
         }
      }
      
      public function guiBattleHudDeployReady() : void
      {
         var _loc1_:BattleStateDeploy = _fsm.current as BattleStateDeploy;
         if(_loc1_)
         {
            _loc1_.autoDeployLocal();
         }
      }
      
      private function timerHandler(param1:TimerEvent) : void
      {
         if(!_fsm)
         {
            return;
         }
         var _loc2_:BattleStateDeploy = _fsm.current as BattleStateDeploy;
         if(_loc2_)
         {
            if(battleHudPageLoadHelper.guihud)
            {
               if(!deployTimeoutSoundPlayed)
               {
                  if(!_loc2_.isLocalDeployed && _loc2_.timeoutMs > 0 && _loc2_.timeoutRemainingMs < 10500)
                  {
                     deployTimeoutSoundPlayed = true;
                     end_turn_timer_sound = end_turn_timer_sound = config.soundSystem.controller.playSound("ui_end_turn_timer",null);
                  }
               }
               if(_loc2_.timeoutPercent)
               {
                  battleHudPageLoadHelper.guihud.deployPercent = _loc2_.timeoutPercent;
               }
            }
            return;
         }
         var _loc3_:BattleStateTurnBase = _fsm.current as BattleStateTurnBase;
         if(_loc3_)
         {
            if(battleHudPageLoadHelper.initiative)
            {
               battleHudPageLoadHelper.initiative.turnCommitted = !turn || turn.committed || turn.complete;
               if(turn && turnPlayedTimeout != turn)
               {
                  if(!turn.committed && _loc3_.timeoutMs > 0 && _loc3_.timeoutRemainingMs < 10500)
                  {
                     turnPlayedTimeout = turn;
                     end_turn_timer_sound = end_turn_timer_sound = config.soundSystem.controller.playSound("ui_end_turn_timer",null);
                     if(turn.entity.isPlayer)
                     {
                        battleHudPageLoadHelper.initiative.displayLowOnTime(width,height);
                     }
                  }
               }
               battleHudPageLoadHelper.initiative.timerPercent = _loc3_.timeoutPercent;
               return;
            }
         }
      }
      
      private function currentHandler(param1:FsmEvent) : void
      {
         if(end_turn_timer_sound != null)
         {
            end_turn_timer_sound.stop(false);
            end_turn_timer_sound = null;
         }
         updateInfoOnEvent(null);
      }
      
      override protected function resizeHandler() : void
      {
         if(battleHudPageLoadHelper.guihud)
         {
            battleHudPageLoadHelper.guihud.setSize(width,height);
         }
         if(battleHudPageLoadHelper.options)
         {
            battleHudPageLoadHelper.options.setSize(width,height);
         }
         if(battleHudPageLoadHelper.initiative)
         {
            // BSF-Client #51: the battle screen only moves the bar when it recognised it, so the
            // helper that puts the bar on screen moves it too.
            battleHudPageLoadHelper.placeInitiative();
            battleHudPageLoadHelper.initiative.resizehandler(width,height);
         }
         if(popupSelfHelper != null)
         {
            popupSelfHelper.positionPopup();
         }
         if(popupEnemyHelper != null)
         {
            popupEnemyHelper.positionPopup();
         }
         hornHelper.resizeHandler();
         updateBattleHelp();
      }
      
      private function cameraMoveHandler(param1:Event) : void
      {
         if(!view)
         {
            throw new IllegalOperationError("Should not get here");
         }
         if(popupSelfHelper != null)
         {
            popupSelfHelper.positionPopup();
         }
         if(popupEnemyHelper != null)
         {
            popupEnemyHelper.positionPopup();
         }
         positionWayPointHandler();
         positionAbilityPopup();
      }
      
      private function turnCommittedHandler(param1:BattleFsmEvent) : void
      {
         if(turn)
         {
            if(battleHudPageLoadHelper.initiative)
            {
               battleHudPageLoadHelper.initiative.turnCommitted = true;
            }
            popupEnemyHelper.setupPopup(null);
            selfPopupLastClicked = false;
            battleHudPageLoadHelper.guiAbilityPopup.hide();
         }
      }
      
      public function get turn() : BattleTurn
      {
         return _turn;
      }
      
      public function set turn(param1:BattleTurn) : void
      {
         if(_turn == param1)
         {
            return;
         }
         if(_turn)
         {
            _turn.removeEventListener("BattleTurnEvent.ABILITY_TARGET",abilityTargetChanged);
            _turn.move.removeEventListener("BattleMoveEvent.WAYPOINT",moveWayPointHandler);
            _turn.move.removeEventListener("BattleMoveEvent.EXECUTING",updateInfoOnEvent);
            _turn.move.removeEventListener("BattleMoveEvent.EXECUTED",moveExecutedHandler);
            _turn.move.removeEventListener("BattleMoveEvent.MOVE_CHANGED",updateInfoOnEvent);
         }
         _turn = param1;
         if(_turn)
         {
            _turn.addEventListener("BattleTurnEvent.ABILITY_TARGET",abilityTargetChanged);
            _turn.move.addEventListener("BattleMoveEvent.WAYPOINT",moveWayPointHandler);
            _turn.move.addEventListener("BattleMoveEvent.EXECUTING",updateInfoOnEvent);
            _turn.move.addEventListener("BattleMoveEvent.EXECUTED",moveExecutedHandler);
            _turn.move.addEventListener("BattleMoveEvent.MOVE_CHANGED",updateInfoOnEvent);
         }
         turnInteractHandler(null);
         moveWayPointHandler(null);
         abilityTargetChanged(null);
      }
      
      private function turnInteractHandler(param1:BattleFsmEvent) : void
      {
         var _loc2_:BattleStateDeploy = null;
         if(_fsm)
         {
            view.showInfoBanner(_fsm.interact);
         }
         if(_turn && _turn.committed)
         {
            logger.info("BattleHudPage.turnInteractHandler ignoring due to _turn.committed");
            return;
         }
         if(battleHudPageLoadHelper.initiative && _fsm)
         {
            _loc2_ = _fsm.current as BattleStateDeploy;
            if(_loc2_ == null)
            {
               battleHudPageLoadHelper.initiative.clearEndButton();
            }
            battleHudPageLoadHelper.initiative.interact(_fsm.interact,interactFromInitiative,turn != null && _fsm.interact != turn.entity);
            interactFromInitiative = false;
            if(_turn)
            {
               _turn.attackMode = false;
               if(selfPopupLastClicked && turn.turnInteract == null)
               {
                  fsm.interact = turn.entity;
               }
               selfPopupLastClicked = false;
            }
            popupEnemyHelper.setupPopup(_abilityCommitted ? null : _turn);
            popupSelfHelper.setupPopup(_abilityCommitted ? null : _turn);
            infoBarHelper.updateInfo();
            return;
         }
      }
      
      private function turnHandler(param1:BattleFsmEvent) : void
      {
         abilityCommitted = false;
         updateInfoOnEvent(null);
         battleHudPageLoadHelper.initiative.turnCommitted = false;
         if(_fsm)
         {
            battleHudPageLoadHelper.setInitiativeEntities(_fsm.order.aliveOrder,false);
         }
         else
         {
            battleHudPageLoadHelper.setInitiativeEntities(null,false);
         }
      }
      
      public function guiInitiativeEndTurn() : void
      {
         var _loc1_:BattleAbilityDef = null;
         if(!board)
         {
            throw new IllegalOperationError("Should not get here");
         }
         if(_turn.committed)
         {
            logger.info("BattleHudPage.guiInitiativeEndTurn ignoring due to _turn.committed");
            return;
         }
         if(_turn && turn.entity)
         {
            if(!_turn.entity.playerControlled)
            {
               logger.info("BattleHudPage.guiInitiativeEndTurn ignoring due to NOT PLAYER CONTROLLED");
               return;
            }
            if(!_turn.move.committed && !_turn.committed)
            {
               _loc1_ = _turn.entity.board.abilityManager.factory.fetchBattleAbilityDef("abl_rest");
               _turn.ability = new BattleAbility(_turn.entity,_loc1_,_turn.entity.board.abilityManager);
            }
            else
            {
               _turn.ability = null;
            }
            _turn.committed = true;
         }
      }
      
      public function guiInitiativeInteract(param1:IEntity) : void
      {
         interactFromInitiative = true;
         fsm.interact = param1 as IBattleEntity;
      }
      
      private function refreshInitiativeHandler(param1:BattleTurnOrderEvent) : void
      {
         battleHudPageLoadHelper.setInitiativeEntities(_fsm.order.aliveOrder,false);
      }
      
      private function boardSetupHandler(param1:BattleBoardEvent) : void
      {
         battleHudPageLoadHelper.guihud.showDeploy(false,true);
         if(battleHudPageLoadHelper.battleGo)
         {
            addChild(battleHudPageLoadHelper.battleGo);
            battleHudPageLoadHelper.battleGo.x = width / 2;
            battleHudPageLoadHelper.battleGo.y = height / 2;
            battleHudPageLoadHelper.battleGo.addEventListener("enterFrame",battleGoEnterFrameHandler);
            battleHudPageLoadHelper.battleGo.gotoAndPlay(1);
         }
      }
      
      public function get board() : BattleBoard
      {
         return _board;
      }
      
      public function set board(param1:BattleBoard) : void
      {
         var _loc2_:* = null;
         var _loc4_:int = 0;
         var _loc3_:IBattleEntity = null;
         if(_board == param1)
         {
            return;
         }
         if(_board)
         {
            _fsm.order.removeEventListener("BattleTurnOrderEvent.PILLAGE",pillageHandler);
            _fsm.removeEventListener("BattleFsmEvent.INTERACT",turnInteractHandler);
            _fsm.removeEventListener("BattleFsmEvent.TURN",turnHandler);
            _fsm.removeEventListener("FsmEvent.CURRENT",currentHandler);
            _fsm.removeEventListener("BattleFsmEvent.TURN_COMMITTED",turnCommittedHandler);
            _fsm.removeEventListener("BattleFsmEvent.TURN_ABILITY",turnAbilityHandler);
            _fsm.removeEventListener("BattleFsmEvent.TURN_ABILITY_TARGETS",turnAbilityTargetHandler);
            camera.removeEventListener("EVENT_CAMERA_MOVED",cameraMoveHandler);
            _fsm.order.removeEventListener("BattleTurnOrderEvent.REFRESH_INITIATIVE",refreshInitiativeHandler);
            _fsm.order.removeEventListener("BattleTurnOrderEvent.PLAY_FORGE_AHEAD_VFX",playForgeAheadVfx);
            _fsm.order.removeEventListener("BattleTurnOrderEvent.PLAY_FORGE_AHEAD_PILLAGE_VFX",playForgeAheadPillageVfx);
            _board.removeEventListener("BattleBoardEvent.BOARDSETUP",boardSetupHandler);
            for each(_loc2_ in parties)
            {
               _loc2_.removeEventListener("BattlePartyEvent.DEPLOYED",updateInfoOnEvent);
            }
            for each(_loc3_ in partyMembers)
            {
               _loc3_.removeEventListener("BattleEntityEvent.DEPLOYMENT_READY",updateInfoOnEvent);
            }
         }
         _board = param1;
         _fsm = _board ? _board.sim.fsm : null;
         camera = board ? board.scene.camera : null;
         parties.splice(0,parties.length);
         partyMembers.splice(0,parties.length);
         hornHelper.board = param1;
         if(_board)
         {
            _fsm.order.addEventListener("BattleTurnOrderEvent.PILLAGE",pillageHandler);
            _fsm.addEventListener("BattleFsmEvent.INTERACT",turnInteractHandler);
            _fsm.addEventListener("BattleFsmEvent.TURN",turnHandler);
            _fsm.addEventListener("FsmEvent.CURRENT",currentHandler);
            _fsm.addEventListener("BattleFsmEvent.TURN_COMMITTED",turnCommittedHandler);
            _fsm.addEventListener("BattleFsmEvent.TURN_ABILITY",turnAbilityHandler);
            _fsm.addEventListener("BattleFsmEvent.TURN_ABILITY_TARGETS",turnAbilityTargetHandler);
            camera.addEventListener("EVENT_CAMERA_MOVED",cameraMoveHandler);
            _fsm.order.addEventListener("BattleTurnOrderEvent.REFRESH_INITIATIVE",refreshInitiativeHandler);
            _fsm.order.addEventListener("BattleTurnOrderEvent.PLAY_FORGE_AHEAD_VFX",playForgeAheadVfx);
            _fsm.order.addEventListener("BattleTurnOrderEvent.PLAY_FORGE_AHEAD_PILLAGE_VFX",playForgeAheadPillageVfx);
            _board.addEventListener("BattleBoardEvent.BOARDSETUP",boardSetupHandler);
            for each(_loc2_ in board.parties)
            {
               if(_loc2_.type == BattlePartyType.LOCAL)
               {
                  parties.push(_loc2_);
                  _loc2_.addEventListener("BattlePartyEvent.DEPLOYED",updateInfoOnEvent);
                  _loc4_ = 0;
                  while(_loc4_ < _loc2_.numMembers)
                  {
                     _loc3_ = _loc2_.getMember(_loc4_);
                     partyMembers.push(_loc3_);
                     _loc3_.addEventListener("BattleEntityEvent.DEPLOYMENT_READY",updateInfoOnEvent);
                     _loc4_++;
                  }
               }
            }
         }
         updateInfoOnEvent(null);
         dispatchEvent(new BattleHudPageEvent("BattleHudPageEvent.BOARDCHANGE"));
      }
      
      private function pillageHandler(param1:BattleTurnOrderEvent) : void
      {
         battleHudPageLoadHelper.playPillageOnce(this);
         battleHudPageLoadHelper.playPillage2Once(this);
         config.gameGuiContext.playSound("ui_pillage");
      }
      
      private function playForgeAheadVfx(param1:BattleTurnOrderEvent) : void
      {
         battleHudPageLoadHelper.playForgeAheadOnce(this);
      }
      
      private function playForgeAheadPillageVfx(param1:BattleTurnOrderEvent) : void
      {
         battleHudPageLoadHelper.playForgeAheadPillageOnce(this);
      }
      
      private function battleGoEnterFrameHandler(param1:Event) : void
      {
         if(battleHudPageLoadHelper.battleGo && battleHudPageLoadHelper.battleGo.currentFrame == battleHudPageLoadHelper.battleGo.framesLoaded)
         {
            battleHudPageLoadHelper.battleGo.stop();
            removeChild(battleHudPageLoadHelper.battleGo);
            battleHudPageLoadHelper.battleGo = null;
         }
      }
      
      public function selfAttackSelect() : void
      {
         config.gameGuiContext.playSound("ui_attack_button");
         turn.attackMode = true;
         fsm.dispatchEvent(new BattleFsmEvent("BattleFsmEvent.TURN_ATTACK"));
         selfPopupLastClicked = true;
      }
      
      public function selfEndTurnSelect() : void
      {
         guiInitiativeEndTurn();
      }
      
      public function checkPopupHelper() : void
      {
         if(!_view)
         {
            return;
         }
         if(!_view || !_view.board || !_view.board.sim)
         {
            return;
         }
         if(!popupEnemyHelper && battleHudPageLoadHelper.guiEnemyPopup)
         {
            popupEnemyHelper = new PopupEnemyHelper(battleHudPageLoadHelper.guiEnemyPopup,_view);
         }
         if(!popupSelfHelper && battleHudPageLoadHelper.guiSelfPopup)
         {
            popupSelfHelper = new PopupSelfHelper(battleHudPageLoadHelper.guiSelfPopup,_view);
         }
      }
      
      public function guiEnemyPopupExecute(param1:String, param2:int) : void
      {
         if(_turn.committed)
         {
            logger.info("BattleHudPage.enemyPopupExeute ignoring due to _turn.committed");
            return;
         }
         var _loc4_:IAbilityDef = _turn.entity.def.attacks.getAbilityDefById(param1);
         var _loc3_:BattleAbilityDef = _loc4_.getAbilityDefForLevel(param2 + 1) as BattleAbilityDef;
         _turn.ability = new BattleAbility(_turn.entity,_loc3_,board.abilityManager);
         _turn.ability.targetSet.setTarget(_turn.turnInteract);
         executeTurnAbility(0);
      }
      
      public function guiEnemyPopupSelect(param1:String, param2:int) : void
      {
         if(!board)
         {
            throw new IllegalOperationError("Should not get here");
         }
         if(_turn.ability && (_turn.ability.executed || _turn.ability.executing))
         {
            return;
         }
         if(abilityCommitted)
         {
            return;
         }
         popupEnemyHelper.selectAbility(_turn,param1,param2);
      }
      
      private function turnAbilityTargetHandler(param1:BattleFsmEvent) : void
      {
         if(turn && turn.ability)
         {
            if(turn.entity.playerControlled)
            {
               if(turn.ability.targetSet.tiles.length > 0)
               {
                  config.gameGuiContext.playSound("ui_skystriker_mark");
               }
            }
         }
         positionAbilityPopup();
      }
      
      public function guiAbilityPopupExecute(param1:int) : void
      {
         config.gameGuiContext.playSound("ui_ability_button");
         executeTurnAbility(param1);
         battleHudPageLoadHelper.guiAbilityPopup.hide();
         infoBarHelper.hideAbilityInfo();
      }
      
      public function guiAbilityPopupChanged(param1:int) : void
      {
         var _loc3_:BattleEntity = null;
         var _loc2_:BattleAbilityDef = _turn.ability.def.getAbilityDefForLevel(Math.max(param1,1)) as BattleAbilityDef;
         var _loc6_:BattleAbility = new BattleAbility(_turn.entity,_loc2_,board.abilityManager);
         _loc6_.targetSet.supressEvents = true;
         if(_loc6_.def.targetRule == BattleAbilityTargetRule.ADJACENT_BATTLEENTITY)
         {
            _loc3_ = _turn.ability.targetSet.targets[0] as BattleEntity;
            updateTargets(_loc6_,_loc3_);
         }
         else
         {
            for each(var _loc5_ in _turn.ability.targetSet.targets)
            {
               _loc6_.targetSet.addTarget(_loc5_);
            }
            for each(var _loc4_ in _turn.ability.targetSet.tiles)
            {
               _loc6_.targetSet.addTile(_loc4_);
            }
         }
         _loc6_.targetSet.supressEvents = false;
         _fsm.removeEventListener("BattleFsmEvent.TURN_ABILITY",turnAbilityHandler);
         _turn.ability = _loc6_;
         _fsm.addEventListener("BattleFsmEvent.TURN_ABILITY",turnAbilityHandler);
      }
      
      public function positionAbilityPopup() : void
      {
         var _loc11_:IBattleEntity = null;
         var _loc4_:Tile = null;
         var _loc3_:Number = NaN;
         var _loc1_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc9_:Number = NaN;
         var _loc7_:Point = null;
         var _loc2_:Point = null;
         var _loc10_:int = 0;
         var _loc6_:StatChangeData = null;
         var _loc5_:BattleAbilityDef = null;
         if(!turn || !turn.ability || turn.ability.executed)
         {
            if(this.battleHudPageLoadHelper.guiAbilityPopup)
            {
               this.battleHudPageLoadHelper.guiAbilityPopup.hide();
            }
            return;
         }
         if(turn.ability.def.tag == BattleAbilityTag.SPECIAL)
         {
            _loc11_ = null;
            _loc4_ = null;
            if(turn.abilityTargets.targets.length > 0)
            {
               if(turn.ability.def.targetRule == BattleAbilityTargetRule.ADJACENT_BATTLEENTITY)
               {
                  _loc11_ = turn.abilityTargets.targets[0];
               }
               else
               {
                  _loc11_ = turn.abilityTargets.targets[turn.abilityTargets.targets.length - 1];
               }
            }
            else if(turn.abilityTargets.tiles.length > 0)
            {
               _loc4_ = turn.abilityTargets.tiles[turn.abilityTargets.tiles.length - 1];
            }
            if(_loc11_ || _loc4_)
            {
               if(_loc11_)
               {
                  _loc3_ = _loc11_.x + _loc11_.width / 2;
                  _loc1_ = _loc11_.y + _loc11_.length / 2;
               }
               else
               {
                  _loc3_ = _loc4_.x + _loc4_.rect.width / 2;
                  _loc1_ = _loc4_.y + _loc4_.rect.length / 2;
               }
               _loc8_ = _loc3_ * view.units;
               _loc9_ = _loc1_ * view.units;
               _loc7_ = view.getScreenPointGlobal(_loc8_,_loc9_);
               _loc2_ = this.battleHudPageLoadHelper.guiAbilityPopup.movieClip.parent.globalToLocal(_loc7_);
               this.battleHudPageLoadHelper.guiAbilityPopup.moveTo(_loc2_.x,_loc2_.y);
               _loc10_ = 0;
               if(turn.ability.def.displayDamageUI)
               {
                  _loc6_ = new StatChangeData();
                  BattleAbility.getStatChange(turn.ability.def,turn.entity,StatType.STRENGTH,_loc6_,_loc11_,turn.move);
                  _loc10_ = _loc6_.amount;
               }
               _loc5_ = turn.ability.def;
               if(!turn.ability.def.suppressOptionalStars)
               {
                  _loc5_ = turn.entity.highestAvailableAbilityDef() as BattleAbilityDef;
               }
               this.battleHudPageLoadHelper.guiAbilityPopup.show(_loc5_,_loc10_);
            }
            else
            {
               this.battleHudPageLoadHelper.guiAbilityPopup.hide();
            }
         }
      }
      
      private function abilityTargetChanged(param1:BattleTurnEvent) : void
      {
         positionAbilityPopup();
      }
      
      private function turnAbilityHandler(param1:BattleFsmEvent) : void
      {
         if(turn && !turn.ability)
         {
            if(turn.entity.playerControlled)
            {
               config.gameGuiContext.playSound("ui_ability_cancel");
            }
         }
         positionAbilityPopup();
         updateInfoOnEvent(param1);
      }
      
      private function executeTurnAbility(param1:int) : void
      {
         var _loc2_:BattleAbilityDef = null;
         var _loc6_:BattleAbility = null;
         var _loc3_:BattleEntity = null;
         if(!_turn.ability)
         {
            return;
         }
         if(!_turn.ability.checkCosts(true))
         {
            logger.info("Ability costs cannot be paid, aborting exec");
            _turn.ability = null;
            return;
         }
         if(param1 > 0)
         {
            _loc2_ = _turn.ability.def.getAbilityDefForLevel(param1) as BattleAbilityDef;
            _loc6_ = new BattleAbility(_turn.entity,_loc2_,board.abilityManager);
            _loc6_.targetSet.supressEvents = true;
            if(_loc6_.def.targetRule == BattleAbilityTargetRule.ADJACENT_BATTLEENTITY)
            {
               _loc3_ = _turn.ability.targetSet.targets[0] as BattleEntity;
               updateTargets(_loc6_,_loc3_);
            }
            else
            {
               for each(var _loc5_ in _turn.ability.targetSet.targets)
               {
                  _loc6_.targetSet.addTarget(_loc5_);
               }
               for each(var _loc4_ in _turn.ability.targetSet.tiles)
               {
                  _loc6_.targetSet.addTile(_loc4_);
               }
            }
            _loc6_.targetSet.supressEvents = false;
            _turn.ability = _loc6_;
         }
         abilityCommitted = true;
         if(!_turn.move.committed)
         {
            _turn.move.setCommitted("BattleHudPage.executeTurnAbility " + _turn.ability);
         }
         _turn.committed = true;
      }
      
      public function selfAbilitySelect(param1:String) : void
      {
         if(_turn.ability)
         {
            if(_turn.ability.executed || _turn.ability.executing)
            {
               return;
            }
         }
         config.gameGuiContext.playSound("ui_ability_button");
         var _loc2_:BattleAbilityDef = _turn.entity.highestAvailableAbilityDef() as BattleAbilityDef;
         if(_loc2_ && _loc2_.level > 0)
         {
            _turn.ability = new BattleAbility(_turn.entity,_loc2_,board.abilityManager);
            if(_loc2_.targetRule == BattleAbilityTargetRule.SELF)
            {
               _turn.abilityTargets.setTarget(_turn.entity);
               _turn.targetsUpdated();
            }
         }
         selfPopupLastClicked = true;
         battleHudPageLoadHelper.initiative.interact(_fsm.interact,false,false);
         infoBarHelper.showAbilityInfo();
      }
      
      public function get abilityCommitted() : Boolean
      {
         return _abilityCommitted;
      }
      
      public function set abilityCommitted(param1:Boolean) : void
      {
         _abilityCommitted = param1;
         popupEnemyHelper.enabled = !_abilityCommitted;
         popupSelfHelper.enabled = !_abilityCommitted;
         battleHudPageLoadHelper.guiAbilityPopup.hide();
      }
      
      private function positionWayPointHandler() : void
      {
         if(!turn || !turn.move || !turn.move.wayPointTile)
         {
            return;
         }
         if(!battleHudPageLoadHelper || !battleHudPageLoadHelper.guiMovePopup || !battleHudPageLoadHelper.guiMovePopup.movieClip.visible)
         {
            return;
         }
         var _loc3_:Number = turn.move.wayPointTile.x + turn.entity.width / 2;
         var _loc1_:Number = turn.move.wayPointTile.y + turn.entity.length / 2;
         var _loc5_:Number = _loc3_ * view.units;
         var _loc6_:Number = _loc1_ * view.units;
         var _loc4_:Point = view.getScreenPointGlobal(_loc5_,_loc6_);
         var _loc2_:Point = this.battleHudPageLoadHelper.guiMovePopup.movieClip.parent.globalToLocal(_loc4_);
         this.battleHudPageLoadHelper.guiMovePopup.moveTo(_loc2_.x,_loc2_.y);
      }
      
      private function moveWayPointHandler(param1:BattleMoveEvent) : void
      {
         var _loc2_:int = 0;
         var _loc3_:int = 0;
         var _loc4_:int = 0;
         if(!board || !board.boardSetup)
         {
            return;
         }
         if(turn && !turn.move.committed && turn.move.wayPointTile && turn.move.wayPointTile != turn.move.first)
         {
            _loc2_ = turn.move.wayPointSteps - 1;
            _loc3_ = int(turn.entity.stats.getValue(StatType.MOVEMENT));
            _loc4_ = Math.max(0,_loc2_ - _loc3_);
            this.battleHudPageLoadHelper.guiMovePopup.show(_loc4_);
            positionWayPointHandler();
         }
         else
         {
            battleHudPageLoadHelper.guiMovePopup.hide();
         }
      }
      
      private function moveExecutedHandler(param1:BattleMoveEvent) : void
      {
         popupEnemyHelper.setupPopup(abilityCommitted ? null : turn);
         popupSelfHelper.setupPopup(abilityCommitted ? null : turn);
         updateInfoOnEvent(param1);
      }
      
      public function selfMoveSelect() : void
      {
         config.gameGuiContext.playSound("ui_movement_button");
         fsm.interact = null;
      }
      
      public function guiMovePopupExecute() : void
      {
         if(!turn.move.committed)
         {
            config.gameGuiContext.playSound("ui_movement_button");
            turn.move.setCommitted("BattleHudPage.guiMovePopupExecute");
         }
         battleHudPageLoadHelper.guiMovePopup.hide();
      }
      
      public function guiMovePopupOver() : void
      {
         if(!turn.move.committed)
         {
            turn.move.trimStepsToWaypoint();
         }
      }
      
      private function updateInfoOnEvent(param1:Event) : void
      {
         if(fsm && fsm.currentClass == BattleStateDeploy)
         {
            battleHudPageLoadHelper.guihud.showDeploy(true,true);
            checkDeploymentInitiative();
         }
         moveWayPointHandler(null);
         if(battleHudPageLoadHelper.initiative)
         {
            battleHudPageLoadHelper.initiative.clearEndButton();
         }
         infoBarHelper.updateInfo();
      }
      
      private function toggleInfoFunc(param1:CmdExec) : void
      {
         if(!(_fsm.current as BattleStateDeploy))
         {
            _sceneView.showHelp = !_sceneView.showHelp;
         }
      }
      
      public function toggleQuestionMarkHelp() : void
      {
         _questionMarkHelpEnabled = !_questionMarkHelpEnabled;
         updateBattleHelp();
      }
      
      private function updateBattleHelp() : void
      {
         if(battleHudPageLoadHelper.battleHelp)
         {
            if(_questionMarkHelpEnabled)
            {
               if(!battleHudPageLoadHelper.battleHelp.movieClip.parent)
               {
                  this.addChild(battleHudPageLoadHelper.battleHelp.movieClip);
               }
               // BSF-Client #51: GuiBattleHelp is inside battle.swf too, and throws on a bar the battle
               // screen refused, leaving its text boxes in a heap. guihud.initiative is null then, and
               // the help hides the two boxes about the bar and places the rest.
               battleHudPageLoadHelper.battleHelp.updateHelp(hornHelper.horn,battleHudPageLoadHelper.guihud.initiative,_chat,battleHudPageLoadHelper.options,this.width);
            }
            else if(battleHudPageLoadHelper.battleHelp.movieClip.parent)
            {
               this.removeChild(battleHudPageLoadHelper.battleHelp.movieClip);
            }
         }
      }
      
      public function guiOptionsSetChat(param1:Boolean) : void
      {
         dispatchEvent(new BattleHudPageEvent("BattleHudPageEvent.CHAT_ENABLED"));
      }
      
      public function guiOptionsToggleFullcreen() : void
      {
         config.context.appInfo.toggleFullscreen();
      }
      
      public function guiOptionsQuitGame() : void
      {
         config.context.appInfo.exitGame("options");
      }
      
      public function guiOptionsSetMusic(param1:Boolean) : void
      {
         config.soundSystem.musicEnabled = param1;
         config.globalPrefs.setPref("option_music",param1);
      }
      
      public function guiOptionsSetSfx(param1:Boolean) : void
      {
         config.soundSystem.sfxEnabled = param1;
         config.soundSystem.ambienceEnabled = param1;
         config.globalPrefs.setPref("option_sfx",param1);
      }
      
      public function guiOptionsSurrenderMatch() : void
      {
         this._fsm.surrender();
      }
      
      private function updateTargets(param1:BattleAbility, param2:BattleEntity) : void
      {
         var _loc7_:int = 0;
         var _loc5_:IBattleEntity = null;
         var _loc8_:Vector.<IBattleEntity> = new Vector.<IBattleEntity>();
         var _loc3_:IBattleEntity = param1.caster;
         var _loc6_:BattleAbilityTargetRule = param1.def.targetRule;
         selectAdjacent(_loc3_,turn.move.last.location,_loc6_,_loc8_);
         var _loc4_:Vector.<IBattleEntity> = new Vector.<IBattleEntity>();
         sortClockwise(_loc3_,param2,_loc8_,_loc4_);
         _loc7_ = 0;
         while(_loc7_ < param1.def.targetCount && _loc7_ < _loc4_.length)
         {
            _loc5_ = _loc4_[_loc7_];
            param1.targetSet.addTarget(_loc5_);
            _loc7_++;
         }
      }
      
      private function sortClockwise(param1:IBattleEntity, param2:IBattleEntity, param3:Vector.<IBattleEntity>, param4:Vector.<IBattleEntity>) : void
      {
         var _loc6_:Number = NaN;
         var _loc8_:Number = NaN;
         var _loc12_:Number = NaN;
         var _loc11_:Object = null;
         if(param3.length == 0)
         {
            return;
         }
         var _loc10_:Number = Math.atan2(param2.centerX - param1.centerX,param2.centerY - param1.centerY);
         var _loc9_:Array = [];
         for each(var _loc5_ in param3)
         {
            _loc6_ = _loc5_.centerX - param1.centerX;
            _loc8_ = _loc5_.centerY - param1.centerY;
            _loc12_ = Math.atan2(_loc6_,_loc8_);
            _loc12_ = _loc12_ - _loc10_;
            _loc12_ = -_loc12_;
            _loc12_ = MathUtil.radians2Pi(_loc12_);
            _loc11_ = {
               "angle":_loc12_,
               "entity":_loc5_
            };
            _loc9_.push(_loc11_);
         }
         _loc9_.sortOn(["angle"]);
         param4.splice(0,param4.length);
         for each(var _loc7_ in _loc9_)
         {
            param4.push(_loc7_.entity);
         }
      }
      
      private function selectAdjacent(param1:IBattleEntity, param2:TileLocation, param3:BattleAbilityTargetRule, param4:Vector.<IBattleEntity>) : void
      {
         var _loc8_:int = 0;
         var _loc5_:IBattleEntity = null;
         var _loc7_:IBattleEntity = null;
         var _loc6_:Vector.<IBattleEntity> = new Vector.<IBattleEntity>();
         param1.board.findAllAdjacentEntities(param1,_loc6_);
         _loc8_ = 0;
         while(_loc8_ < _loc6_.length)
         {
            _loc5_ = _loc6_[_loc8_];
            _loc7_ = _loc5_ as IBattleEntity;
            if(_loc7_)
            {
               if(param3.isValid(param1,_loc7_,null,false))
               {
                  param4.push(_loc7_);
               }
            }
            _loc8_++;
         }
      }
   }
}

