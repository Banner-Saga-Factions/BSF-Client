package game.cfg
{
   import engine.achievement.AchievementListDef;
   import engine.achievement.AchievementListDefVars;
   import engine.anim.def.AnimClipDef;
   import engine.anim.view.AnimClipSprite;
   import engine.anim.view.AnimController;
   import engine.battle.SceneListDef;
   import engine.battle.SceneListDefVars;
   import engine.battle.SceneListItemDef;
   import engine.battle.ability.def.BattleAbilityDefFactory;
   import engine.battle.ability.def.BattleAbilityDefFactoryVars;
   import engine.battle.ability.effect.op.def.IdEffectOpRegistry;
   import engine.battle.ability.effect.op.model.Op_WaitForActionComplete;
   import engine.battle.board.def.BattleBoardTriggerDefManager;
   import engine.battle.board.def.BattleBoardTriggerDefWrangler;
   import engine.core.RunMode;
   import engine.core.cmd.CmdExec;
   import engine.core.cmd.ShellCmdManager;
   import engine.core.fsm.StateData;
   import engine.core.locale.Locale;
   import engine.core.locale.LocaleCategory;
   import engine.core.locale.LocaleWrangler;
   import engine.core.logging.ILogger;
   import engine.core.logging.Logger;
   import engine.core.pref.PrefBag;
   import engine.core.util.EngineCoreContext;
   import engine.core.util.Enum;
   import engine.def.BooleanVars;
   import engine.entity.def.EntityClassDefList;
   import engine.entity.def.EntityClassDefWrangler;
   import engine.entity.def.IEntityListDef;
   import engine.entity.def.Legend;
   import engine.gui.GuiButtonState;
   import engine.gui.GuiEventEater;
   import engine.gui.IGuiEventEater;
   import engine.resource.AssetIndex;
   import engine.resource.MovieClipResource;
   import engine.resource.ResourceManager;
   import engine.resource.def.DefWrangler;
   import engine.resource.def.DefWranglerWrangler;
   import engine.saga.Saga;
   import engine.saga.SagaDefLoader;
   import engine.scene.SceneControllerConfig;
   import engine.session.Alert;
   import engine.session.AlertManager;
   import engine.session.AlertOrientationType;
   import engine.session.AlertStyleType;
   import engine.session.NewsDef;
   import engine.sound.IFevPreloader;
   import engine.sound.config.FmodSoundSystem;
   import engine.sound.config.ISoundSystem;
   import engine.steamworks.ISteamworks;
   import flash.display.DisplayObject;
   import flash.events.Event;
   import flash.events.EventDispatcher;
   import flash.events.TimerEvent;
   import flash.system.Capabilities;
   import flash.utils.Timer;
   import game.entity.GameStatCosts;
   import game.entity.GameStatCostsWrangler;
   import game.gui.GameGuiContext;
   import game.gui.GuiAlertManager;
   import game.gui.IGuiDialog;
   import game.saga.GameSaga;
   import game.session.GameFsm;
   import game.session.actions.SessionSteamOverlayTxn;
   import game.session.states.AssembleHeroesState;
   import game.session.states.GameStateDataEnum;
   import game.session.states.SceneLoadState;
   import game.session.states.VideoQueueState;
   import game.session.states.VideoTutorial1State;
   import game.session.states.VideoTutorial2State;
   import game.session.states.tutorial.TutorialEndState;
   import game.view.GamePageManagerAdapter;
   import game.view.IDialogLayer;
   import game.view.TutorialLayer;
   import game.view.TutorialTooltipAlign;
   import game.view.TutorialTooltipAnchor;
   import tbs.srv.data.FriendsData;
   
   public class GameConfig extends EventDispatcher
   {
      
      public static const PROTOCOL_VERSION:int = 11;
      
      public static const ASSETS_VERSION:int = 6;
      
      public static const EVENT_ACCOUNT_INFO:String = "GameConfig.EVENT_ACCOUNT_INFO";
      
      public static const EVENT_FACTIONS:String = "GameConfig.EVENT_FACTIONS";
      
      public static const EVENT_SAGA:String = "GameConfig.EVENT_SAGA";
      
      private static const PREFS_VERSION:int = 2;
      
      public static const PREF_NEWS_READ_DATE:String = "news_date";
      
      public static const PREF_USERNAME:String = "username";
      
      public static const PREF_BATTLE_FIRST_TIME:String = "battle_first_time";
      
      public static const PREF_STRAND_TUTORIAL_PULSE:String = "strand_tutorial_pulse";
      
      public static const PREF_PASSWORD:String = "password";
      
      public static const PREF_SERVERNAME:String = "servername";
      
      public static const PREF_SHOW_PERF:String = "show_perf";
      
      public static const PREF_GUIDEPOST_COMPLETE_:String = "guidepost_complete_";
      
      public static const PREF_LAST_DAILY_LOGIN_STREAK:String = "last_daily_login_streak";
      
      public static const PREF_OPTION_SFX:String = "option_sfx";
      
      public static const PREF_OPTION_MUSIC:String = "option_music";
      
      public static const PREF_OPTION_CHAT:String = "option_chat";
      
      public static const PREF_OPTION_FULLSCREEN:String = "option_fullscreen";
      
      private static const COMBAT_ASSETS_DEF_URL:String = "common/battle/battle_assets.json.z";
      
      private static const STAT_COSTS_URL:String = "common/character/stat_costs.json.z";
      
      private static const CHARACTER_CLASS_DEFS_URL:String = "common/character/character_classes.json.z";
      
      private static const PROP_CLASS_DEFS_URL:String = "common/battle/prop/prop_classes.json.z";
      
      private static const TRIGGER_CLASS_DEFS_URL:String = "common/battle/trigger/trigger_defs.json.z";
      
      private static const STARTING_ROSTER_URL:String = "common/character/starting_roster.json.z";
      
      private static const LOCALE_URL:String = "common/locale/en.json.z";
      
      private static const ASSETS_CONFIG_URL:String = "common/assets_config.json.z";
      
      private static const STATIC_SOUND_LIBRARY_URL:String = "common/sound/sound_assets.json.z";
      
      private static const AMBIENCE_URL:String = "common/sound/sound_ambience.json.z";
      
      private static const SCENE_LIST_URL:String = "common/battle/battle_scene_list.json.z";
      
      private static const ACHIEVEMENT_DEFS_URL:String = "common/achievement/achievement_defs.json.z";
      
      private static const READY_DEBUG:Boolean = true;
      
      public var abilityFactory:BattleAbilityDefFactoryVars;
      
      public var context:EngineCoreContext;
      
      public var animDispatcher:EventDispatcher = new EventDispatcher();
      
      public var resman:ResourceManager;
      
      public var guiresman:ResourceManager;
      
      public var assets:GameAssetsDef;
      
      public var fsm:GameFsm;
      
      public var runMode:RunMode;
      
      public var username:String;
      
      private var _accountInfo:AccountInfoDef;
      
      private var assetIndex:AssetIndex;
      
      public var options:GameOptions = new GameOptions();
      
      private var readyCallback:Function;
      
      public var soundSystem:ISoundSystem;
      
      public var gameGuiContext:GameGuiContext;
      
      public var statCosts:GameStatCosts;
      
      private var soundDriverClazz:Class;
      
      private var _classes:EntityClassDefList;
      
      private var _triggers:BattleBoardTriggerDefManager;
      
      private var localeWrangler:LocaleWrangler;
      
      private var dialogLayer:IDialogLayer;
      
      private var assetsConfigWrangler:DefWrangler;
      
      public var eater:IGuiEventEater;
      
      public var keybinder:GameKeyBinder;
      
      private var _buildRelease:String = "dev";
      
      public var spawnables:IEntityListDef;
      
      public var globalPrefs:PrefBag;
      
      public var shell:ShellCmdManager;
      
      public var steamworks:ISteamworks;
      
      public var systemMessage:SystemMessageManager;
      
      public var purchasableUnits:PurchasableUnits;
      
      public var namegen:NameGenerator;
      
      public var friends:FriendsData;
      
      public var ambienceDef:GameAmbienceDef;
      
      public var sceneListDef:SceneListDef;
      
      public var achievementListDef:AchievementListDef;
      
      public var alerts:AlertManager;
      
      public var guiAlerts:GuiAlertManager;
      
      public var client_language:String = "en";
      
      public var tutorialLayer:TutorialLayer;
      
      public var battleHudConfig:BattleHudConfig = new BattleHudConfig();
      
      public var sceneControllerConfig:SceneControllerConfig = new SceneControllerConfig();
      
      public var saga:Saga;
      
      public var factions:FactionsConfig;
      
      private var _gameServerUrl:String;
      
      public var news:NewsDef;
      
      private var loadingSaga:SagaDefLoader;
      
      private var sagaHappening:String;
      
      private var wranglers:DefWranglerWrangler;
      
      private var fevPreloader:IFevPreloader;
      
      private var ready:Boolean;
      
      public var stashed_account_info:AccountInfoDef;
      
      public var starting_roster:AccountInfoDef;
      
      private var shownLoginStreak:Boolean;
      
      public var pageManager:GamePageManagerAdapter;
      
      public function GameConfig(param1:EngineCoreContext, param2:Class, param3:Class, param4:Function, param5:IDialogLayer, param6:int)
      {
         super();
         param1.logger.info("Build:");
         param1.logger.info("        Version: " + param1.appInfo.buildVersion);
         param1.logger.info("             Id: " + param1.appInfo.buildId);
         param1.logger.info("Capabilities:");
         param1.logger.info("      isDebugger: " + Capabilities.isDebugger);
         param1.logger.info("        language: " + Capabilities.language);
         param1.logger.info("    manufacturer: " + Capabilities.manufacturer);
         param1.logger.info("              os: " + Capabilities.os);
         param1.logger.info("pixelAspectRatio: " + Capabilities.pixelAspectRatio + ", dpi: " + Capabilities.screenDPI);
         param1.logger.info("      playerType: " + Capabilities.playerType);
         param1.logger.info("      resolution: " + Capabilities.screenResolutionX + " x " + Capabilities.screenResolutionY);
         param1.logger.info(" touchscreenType: " + Capabilities.touchscreenType);
         param1.logger.info("         version: " + Capabilities.version);
         IdEffectOpRegistry.register();
         this.context = param1;
         this.readyCallback = param4;
         this.soundDriverClazz = param3;
         this.dialogLayer = param5;
         this.eater = new GuiEventEater();
         this.alerts = new AlertManager(param1.logger);
         buildRelease = param1.appInfo.buildRelease;
         shell = new ShellCmdManager(logger);
         keybinder = new GameKeyBinder(this,param6);
         addShellCmds();
         accountInfo = new AccountInfoDef(this);
         globalPrefs = new PrefBag("global_" + param6,2,logger,[{
            "key":"username",
            "value":""
         },{
            "key":"password",
            "value":""
         },{
            "key":"servername",
            "value":""
         },{
            "key":"show_perf",
            "value":false
         },{
            "key":"strand_tutorial_pulse",
            "value":true
         },{
            "key":"pg_help_pulse",
            "value":true
         },{
            "key":"pg_roster_first_time",
            "value":true
         },{
            "key":"pg_ability_first_time",
            "value":true
         },{
            "key":"battle_first_time",
            "value":true
         },{
            "key":"battle_first_time",
            "value":true
         },{
            "key":"option_sfx",
            "value":true
         },{
            "key":"option_music",
            "value":true
         },{
            "key":"option_fullscreen",
            "value":true
         },{
            "key":"option_chat",
            "value":true
         }]);
      }
      
      public static function getGuidepostCompletePref(param1:String) : String
      {
         return "guidepost_complete_" + param1;
      }
      
      public static function massageResourcePath(param1:String, param2:ILogger, param3:String) : String
      {
         if(param3 == null)
         {
            param3 = "";
         }
         if(param3)
         {
            try
            {
               param3 = transformUrl(param1,param3);
            }
            catch(e:Error)
            {
               param2.error("Failed to transform path " + param3 + ": " + e.getStackTrace());
            }
         }
         return param3;
      }
      
      private static function transformUrl(param1:String, param2:String) : String
      {
         var _loc6_:int = 0;
         var _loc9_:int = 0;
         var _loc3_:int = 0;
         if(param2.indexOf("://") > 0)
         {
            return param2;
         }
         var _loc7_:int = 0;
         var _loc10_:int = 0;
         while(true)
         {
            _loc6_ = param2.indexOf("../",_loc7_);
            if(_loc6_ < 0)
            {
               break;
            }
            _loc10_++;
            _loc7_ = _loc6_ + 3;
         }
         var _loc4_:int = param1.length - 1;
         _loc9_ = 0;
         while(_loc9_ < _loc10_)
         {
            _loc3_ = param1.lastIndexOf("/",_loc4_ - 1);
            if(_loc3_ < 0)
            {
               throw new ArgumentError("fail -- cannot descend back " + _loc9_ + "/" + _loc10_ + " folders into root " + param1);
            }
            _loc4_ = _loc3_;
            _loc9_++;
         }
         var _loc5_:String = param1.substring(0,_loc4_ + 1);
         var _loc8_:String = param2.substring(_loc7_);
         return _loc5_ + _loc8_;
      }
      
      public function startLoading() : void
      {
         if(!gameServerUrl)
         {
            if(runMode != RunMode.DEVELOPER)
            {
               // PATCH (#135): options that name no server mean this PC, never a live server.
               gameServerUrl = CommunityServer.THIS_PC;
            }
         }
         if(gameServerUrl && gameServerUrl.charAt(gameServerUrl.length - 1) != "/")
         {
            gameServerUrl += "/";
         }
         if(!username)
         {
            username = globalPrefs.getPref("username");
            if(!username)
            {
               username = new Date().time.toString(16);
            }
         }
         context.logger.info("CONFIG runMode=" + runMode);
         context.logger.info("CONFIG assets=" + options.assetPath);
         context.logger.info("CONFIG gui=" + options.guiPath);
         context.logger.info("CONFIG server=" + gameServerUrl);
         resman = new ResourceManager(assetIndex,options.assetPath,context.logger);
         guiresman = new ResourceManager(assetIndex,options.guiPath,context.logger);
         guiresman.getResource("loading.swf/assets.loading",MovieClipResource);
         assetsConfigWrangler = new DefWrangler("common/assets_config.json.z",logger,resman,assetsConfigWranglerReadyHandler);
         assetsConfigWrangler.load();
         tutorialLayer.addEventListener("TutorialLayer.READY",tutorialLayerReadyHandler);
         tutorialLayer.load(guiresman);
         // PATCH (#377): the stock game asked stoicstudio.com for a news file here, on every launch.
         // That showed the player's IP address and game version to a server that is not ours, and the
         // file is long gone. The empty news is what the stock game ended up with when the request failed.
         news = new NewsDef();
      }
      
      public function loadFactions() : void
      {
         if(saga)
         {
            saga.cleanup();
            saga = null;
            dispatchEvent(new Event("GameConfig.EVENT_SAGA"));
         }
         if(factions)
         {
            factions.cleanup();
         }
         factions = new FactionsConfig(this,factionsReadyCallback);
         factions.load();
      }
      
      private function factionsReadyCallback() : void
      {
         soundSystem.ambienceId = "ambience_long";
         dispatchEvent(new Event("GameConfig.EVENT_FACTIONS"));
      }
      
      public function loadSaga(param1:String, param2:String) : void
      {
         sagaHappening = param2;
         if(factions)
         {
            factions.cleanup();
            factions = null;
            dispatchEvent(new Event("GameConfig.EVENT_FACTIONS"));
         }
         options.newMusic = true;
         if(saga)
         {
            sceneListDef.purgeSku(saga.def.id);
            _classes = null;
            saga.cleanup();
            shell.removeShell("saga");
            saga = null;
         }
         loadingSaga = new SagaDefLoader(param1,sagaDefReadyCallback,resman,context.logger,context.locale,classes,abilityFactory,soundSystem);
      }
      
      private function sagaDefReadyCallback(param1:SagaDefLoader) : void
      {
         logger.debug("GameConfig.sagaDefReadyCallback START");
         if(param1 != loadingSaga)
         {
            return;
         }
         loadingSaga = null;
         if(!param1.sagaDef)
         {
            context.appInfo.terminateError("Failed to load saga, quitting");
            return;
         }
         saga = new GameSaga(this,param1.sagaDef,resman);
         saga.load(sagaLoadedHandler);
      }
      
      private function sagaLoadedHandler(param1:Saga) : void
      {
         if(param1 != saga)
         {
            return;
         }
         spawnables = saga.def.cast;
         logger.debug("GameConfig.sagaLoadedHandler SKU MERGE");
         sceneListDef.mergeSku(saga.def.id,saga.def.scenes);
         logger.debug("GameConfig.sagaLoadedHandler SKU MERGED");
         saga.def.classes.parent = classes;
         _classes = saga.def.classes;
         dispatchEvent(new Event("GameConfig.EVENT_SAGA"));
         shell.addShell("saga",saga.shell);
         logger.debug("GameConfig.sagaLoadedHandler END, STARTING");
         saga.start(sagaHappening);
      }
      
      private function tutorialLayerReadyHandler(param1:Event) : void
      {
         checkReady();
      }
      
      public function cleanup() : void
      {
         if(saga)
         {
            saga.cleanup();
            saga = null;
         }
         if(factions)
         {
            factions.cleanup();
            factions = null;
         }
         if(fsm && fsm.current)
         {
            fsm.stopFsm(false);
         }
      }
      
      private function assetsConfigWranglerReadyHandler(param1:DefWrangler) : void
      {
         if(!param1.vars)
         {
            context.appInfo.terminateError("assetsConfigWranglerReadyHandler unable to load");
            return;
         }
         var _loc2_:int = int(param1.vars.assets_version);
         if(_loc2_ != 6)
         {
            context.appInfo.terminateError("ASSETS_VERSION expected 6, but found " + _loc2_ + ".  Your client is incompatible with the assets.");
            return;
         }
         logger.info("GameConfig.assetsConfigWranglerReadyHandler");
         LocaleCategory;
         GuiButtonState;
         localeWrangler = new LocaleWrangler("common/locale/en.json.z",context.logger,resman,localeWranglerReadyHandler,LocaleCategory,false);
         localeWrangler.load();
      }
      
      private function localeWranglerReadyHandler(param1:DefWrangler) : void
      {
         logger.info("GameConfig.localeWranglerReadyHandler");
         if(!localeWrangler.locale)
         {
            context.logger.error("LocaleWrangler failed to load locale, generating silenced stub");
            context.locale = new Locale(new Logger("/dev/null"));
         }
         else
         {
            context.locale = localeWrangler.locale;
         }
         systemMessage = new SystemMessageManager(context.locale);
         purchasableUnits = new PurchasableUnits(this);
         friends = new FriendsData(logger);
         abilityFactory = new BattleAbilityDefFactoryVars(resman,logger,context.locale.getLocalizer(LocaleCategory.ABILITY),abilityCompleteHandler);
         wranglers = new DefWranglerWrangler("game",resman,logger);
         wranglers.add(new GameStatCostsWrangler("common/character/stat_costs.json.z",logger,resman,null));
         soundSetup();
         wranglers.add(new EntityClassDefWrangler("common/character/character_classes.json.z",logger,resman,context.locale,null));
         wranglers.add(new EntityClassDefWrangler("common/battle/prop/prop_classes.json.z",logger,resman,context.locale,null));
         wranglers.wrangle("common/character/starting_roster.json.z");
         wranglers.wrangle("common/sound/sound_ambience.json.z");
         wranglers.wrangle("common/battle/battle_scene_list.json.z");
         wranglers.wrangle("common/achievement/achievement_defs.json.z");
         wranglers.add(new BattleBoardTriggerDefWrangler("common/battle/trigger/trigger_defs.json.z",logger,resman,null));
         namegen = new NameGenerator(resman,namegenCompleteHandler);
         assets = new GameAssetsDef("common/battle/battle_assets.json.z",this,combatAssetsCompleteHandler);
         if(assets.ready)
         {
            checkReady();
         }
         namegen.load();
         wranglers.addEventListener("complete",wranglersHandler);
         wranglers.load();
      }
      
      private function wranglersHandler(param1:Event) : void
      {
         checkReady();
      }
      
      private function namegenCompleteHandler(param1:NameGenerator) : void
      {
         checkReady();
      }
      
      private function soundSetup() : void
      {
         var _loc1_:FmodSoundSystem = new FmodSoundSystem(resman,"common/sound/sound_assets.json.z",soundDriverClazz,soundConfigReady,context.logger);
         _loc1_.enabled = options.soundEnabled;
         soundSystem = _loc1_;
         _loc1_.init(options.fmodProfile);
      }
      
      private function soundConfigReady() : void
      {
         if(options.fmodPort)
         {
            soundSystem.driver.netEventSystem_Init(options.fmodPort);
         }
         fevPreloader = soundSystem.driver.fevPreloader;
         fevPreloader.addFev("common/fmod/world.fev");
         fevPreloader.addFev("common/fmod/test.fev");
         fevPreloader.addFev("common/fmod/reverb.fev");
         fevPreloader.addFev("common/fmod/character.fev");
         fevPreloader.load(fevPreloaderCompleteHandler);
         checkReady();
      }
      
      private function fevPreloaderCompleteHandler(param1:IFevPreloader) : void
      {
         soundSystem.driver.reverbAmbientPreset("default");
         (soundSystem as FmodSoundSystem).createSoundController(soundConfigControllerReady);
         checkReady();
      }
      
      private function soundConfigControllerReady(param1:FmodSoundSystem) : void
      {
         checkReady();
      }
      
      private function guiContextHandler(param1:GameGuiContext) : void
      {
         checkReady();
      }
      
      private function checkGuiContextReady() : Boolean
      {
         var _loc1_:MovieClipResource = null;
         if(gameGuiContext)
         {
            return true;
         }
         if(soundSystem && soundSystem.ready && soundSystem.controller)
         {
            if(assets && assets.ready)
            {
               if(resman && guiresman && dialogLayer)
               {
                  _loc1_ = guiresman.getResource(assets.dialog,MovieClipResource) as MovieClipResource;
                  gameGuiContext = new GameGuiContext(logger,resman,soundSystem.controller,accountInfo,_loc1_,dialogLayer,this);
                  gameGuiContext.load(guiContextHandler);
                  return true;
               }
            }
         }
         return false;
      }
      
      private function waitingOn(param1:String, param2:Object) : Boolean
      {
         logger.debug("GameConfig WAITING on " + param1 + ": " + param2);
         return true;
      }
      
      private function checkReady() : void
      {
         var _loc1_:Boolean = false;
         if(context.appInfo.terminating)
         {
            return;
         }
         if(ready)
         {
            return;
         }
         checkGuiContextReady();
         if(!(wranglers && wranglers.ready))
         {
            _loc1_ = waitingOn("wranglers",wranglers);
         }
         if(factions && !factions.ready)
         {
            _loc1_ = waitingOn("factions",factions);
         }
         if(!(namegen && namegen.ready))
         {
            _loc1_ = waitingOn("namegen",namegen);
         }
         if(!(assets && assets.ready))
         {
            _loc1_ = waitingOn("assets",assets);
         }
         if(!(abilityFactory && abilityFactory.ready))
         {
            _loc1_ = waitingOn("abilityFactory",abilityFactory);
         }
         if(!(soundSystem && soundSystem.driver && fevPreloader && fevPreloader.complete))
         {
            _loc1_ = waitingOn("soundConfig",soundSystem);
         }
         if(!(gameGuiContext && gameGuiContext.ready))
         {
            _loc1_ = waitingOn("gameGuiContext",gameGuiContext);
         }
         if(!tutorialLayer.ready)
         {
            _loc1_ = waitingOn("tutorialLayer",tutorialLayer);
         }
         if(_loc1_)
         {
            return;
         }
         if(!assets.ok)
         {
            context.appInfo.terminateError("Game Assets failed to load, further progress is impossible.");
         }
         else
         {
            finishReady();
         }
      }
      
      private function finishReady() : void
      {
         statCosts = (wranglers.wrangled("common/character/stat_costs.json.z") as GameStatCostsWrangler).statCosts;
         if(!statCosts)
         {
            logger.error("Failed to load stat costs");
            statCosts = new GameStatCosts();
         }
         _classes = new EntityClassDefList();
         _classes.registerAll((wranglers.wrangled("common/character/character_classes.json.z") as EntityClassDefWrangler).manager,logger);
         _classes.registerAll((wranglers.wrangled("common/battle/prop/prop_classes.json.z") as EntityClassDefWrangler).manager,logger);
         _triggers = new BattleBoardTriggerDefManager(logger);
         _triggers.registerAll(wranglers.wrangled("common/battle/trigger/trigger_defs.json.z").vars);
         ambienceDef = new GameAmbienceDef(wranglers.wrangled("common/sound/sound_ambience.json.z").vars,logger);
         sceneListDef = new SceneListDefVars(wranglers.wrangled("common/battle/battle_scene_list.json.z").vars,logger);
         achievementListDef = new AchievementListDefVars(wranglers.wrangled("common/achievement/achievement_defs.json.z").vars,logger,context.locale);
         this.guiAlerts = new GuiAlertManager(alerts,gameGuiContext,guiresman);
         createOfflineAccountInfo();
         fsm = new GameFsm(this);
         shell.addShell("fsm",fsm.shell);
         ready = true;
         readyCallback();
         var _loc1_:Timer = new Timer(10000,1);
         _loc1_.addEventListener("timerComplete",steamTimerCompleteHandler);
         _loc1_.start();
      }
      
      private function steamTimerCompleteHandler(param1:TimerEvent) : void
      {
         var _loc3_:Boolean = false;
         var _loc2_:SessionSteamOverlayTxn = null;
         if(fsm.communicator && fsm.communicator.connected)
         {
            _loc3_ = steamworks.SteamUtils_IsOverlayEnabled();
            logger.info("GameConfig SteamUtils_IsOverlayEnabled = " + _loc3_);
            _loc2_ = new SessionSteamOverlayTxn(fsm.credentials,null,logger,_loc3_);
            _loc2_.send(fsm.communicator);
         }
      }
      
      public function generateStartingRoster(param1:Boolean) : AccountInfoDef
      {
         var _loc2_:AccountInfoDef = new AccountInfoDefVars(wranglers.wrangled("common/character/starting_roster.json.z").vars,this);
         _loc2_.tutorial = param1;
         return _loc2_;
      }
      
      public function createOfflineAccountInfo() : void
      {
         starting_roster = generateStartingRoster(false);
         accountInfo = generateStartingRoster(false);
         if(options.partyOverride)
         {
            accountInfo.legend.party.reset(options.partyOverride);
         }
      }
      
      private function combatAssetsCompleteHandler(param1:GameAssetsDef) : void
      {
         if(!param1.ok)
         {
            context.appInfo.terminateError("Game Assets failed to load, further progress is impossible.");
            return;
         }
         checkReady();
      }
      
      private function abilityCompleteHandler(param1:BattleAbilityDefFactory) : void
      {
         if(param1.errors)
         {
            context.appInfo.terminateError("BattleAbilityDefFactory failed to load, goodbye.");
            return;
         }
         checkReady();
      }
      
      // PATCH (#139): true while a dialog is on screen. The layer hides itself when it has none.
      public function get dialogIsOpen() : Boolean
      {
         return dialogLayer && (dialogLayer as DisplayObject).visible;
      }
      
      public function get logger() : ILogger
      {
         return context.logger;
      }
      
      public function get classes() : EntityClassDefList
      {
         return _classes;
      }
      
      public function get triggers() : BattleBoardTriggerDefManager
      {
         return _triggers;
      }
      
      public function get accountInfo() : AccountInfoDef
      {
         return _accountInfo;
      }
      
      public function get legend() : Legend
      {
         if(saga)
         {
            return saga.caravan.legend;
         }
         if(factions)
         {
            return factions.legend;
         }
         return null;
      }
      
      public function set accountInfo(param1:AccountInfoDef) : void
      {
         _accountInfo = param1;
         if(gameGuiContext)
         {
            gameGuiContext.accountInfo = param1;
         }
         checkShowNews();
         checkLoginStreakAlert();
         dispatchEvent(new Event("GameConfig.EVENT_ACCOUNT_INFO"));
      }
      
      private function checkLoginStreakAlert() : void
      {
         var _loc1_:String = null;
         _loc1_ = "Daily Login Streak";
         var _loc5_:String = null;
         var _loc3_:Alert = null;
         if(!_accountInfo || !globalPrefs)
         {
            return;
         }
         if(_accountInfo.tutorial)
         {
            return;
         }
         if(shownLoginStreak)
         {
            return;
         }
         var _loc2_:AccountInfoDef = _accountInfo;
         if(!_loc2_.daily_login_streak || !fsm || !fsm.session.credentials.sessionKey)
         {
            return;
         }
         shownLoginStreak = true;
         var _loc4_:int = globalPrefs.getPref("last_daily_login_streak");
         if(_loc2_.daily_login_streak != _loc4_ || _loc2_.daily_login_bonus > 0)
         {
            _loc5_ = "Days Logged In: " + _loc2_.daily_login_streak + "\nBonus Renown Remaining: " + _loc2_.daily_login_bonus;
            _loc3_ = Alert.create(0,_loc1_,_loc5_,null,null,AlertOrientationType.LEFT,AlertStyleType.NORMAL,null);
            alerts.addAlert(_loc3_);
            globalPrefs.setPref("last_daily_login_streak",_loc2_.daily_login_streak);
         }
      }
      
      public function addShellCmds() : void
      {
         shell.add("config",shellFuncConfig);
         shell.add("redraw_regions",shellFuncRedrawRegions);
         shell.add("anim",shellFuncAnim);
         shell.add("spritesheet",shellFuncSpritesheet);
         shell.add("skirmish",shellFuncSkirmish);
         shell.add("kiosk",shellFuncKiosk);
         shell.add("beta",shellFuncBeta);
         shell.add("log_anim_events",shellFuncLogAnimEvents);
         shell.add("fmod_sound",shellFuncSound);
         shell.add("fmod_param",shellFuncFmodParam);
         shell.add("alert",shellFuncAlert);
         shell.add("steam_check_overlay",shellFuncSteamCheckOverlay);
         shell.add("steam_activate_overlay",shellFuncSteamActivateOverlay);
         shell.add("steam_user_activate_overlay",shellFuncSteamUserActivateOverlay);
         shell.add("steam_web_activate_overlay",shellFuncSteamWebActivateOverlay);
         shell.add("steam_store_activate_overlay",shellFuncSteamStoreActivateOverlay);
         shell.add("market",shellFuncMarket);
         shell.add("video",shellFuncVideo);
         shell.add("end_tutorial",shellFuncEndTutorial);
         shell.add("vtut1",shellFuncVtut1);
         shell.add("vtut2",shellFuncVtut2);
         shell.add("tt",shellFuncTt);
         shell.add("display_list",shellFuncDisplayList);
         shell.add("dialog",shellFuncDialog);
         shell.add("tourney_join",shellFuncTourneyJoin);
         shell.add("rtf_debug",shellFuncRtfDebug);
         shell.add("assemble",shellFuncAssembleHeroes);
      }
      
      private function shellFuncConfig(param1:CmdExec) : void
      {
         var _loc2_:Array = param1.param;
         logger.info("Config Information");
      }
      
      private function shellFuncRedrawRegions(param1:CmdExec) : void
      {
         var _loc2_:* = 0;
         var _loc3_:Array = param1.param;
         if(_loc3_.length < 2)
         {
            context.appInfo.hideRedrawRegions();
         }
         else
         {
            _loc2_ = uint(_loc3_[1]);
            context.appInfo.showRedrawRegions(_loc2_);
         }
      }
      
      private function shellFuncAnim(param1:CmdExec) : void
      {
         var _loc2_:Array = param1.param;
         if(_loc2_.length >= 2)
         {
            AnimClipDef.setPlaybackMod(_loc2_[1]);
         }
         logger.info("Anim playbackMod: " + AnimClipDef.playbackMod);
      }
      
      private function shellFuncSpritesheet(param1:CmdExec) : void
      {
         var _loc2_:Array = param1.param;
         if(_loc2_.length >= 2)
         {
            AnimClipSprite.ENABLE_SPRITESHEET = _loc2_[1] == "true";
         }
         logger.info("AnimClipSprite.ENABLE_SPRITESHEET: " + AnimClipSprite.ENABLE_SPRITESHEET);
      }
      
      private function shellFuncKiosk(param1:CmdExec) : void
      {
         if(runMode == RunMode.KIOSK)
         {
            runMode = RunMode.DEVELOPER;
         }
         logger.info("RunMode " + runMode);
      }
      
      private function shellFuncBeta(param1:CmdExec) : void
      {
         if(runMode == RunMode.BETA)
         {
            runMode = RunMode.DEVELOPER;
         }
         logger.info("RunMode " + runMode);
      }
      
      private function shellFuncLogAnimEvents(param1:CmdExec) : void
      {
         AnimController.log_anim_events = !AnimController.log_anim_events;
         logger.info("log_anim_events " + AnimController.log_anim_events);
      }
      
      private function shellFuncSound(param1:CmdExec) : void
      {
         var _loc2_:String = null;
         var _loc4_:Number = NaN;
         var _loc3_:String = param1.param[1];
         logger.info("event=" + _loc3_);
         if(param1.param.length >= 3)
         {
            _loc2_ = param1.param[2];
            _loc4_ = Number(param1.param[3]);
            logger.info("param=" + _loc2_ + ", value=" + _loc4_);
            soundSystem.driver.setEventParameter(_loc3_,_loc2_,_loc4_);
         }
         soundSystem.driver.playEvent(_loc3_);
      }
      
      private function shellFuncFmodParam(param1:CmdExec) : void
      {
         if(param1.param.length < 4)
         {
            logger.error("Usage: " + param1.param[0] + " <event> <param> <value>");
            return;
         }
         var _loc3_:String = param1.param[1];
         logger.info("event=" + _loc3_);
         var _loc2_:String = param1.param[2];
         var _loc4_:Number = Number(param1.param[3]);
         logger.info("param=" + _loc2_ + ", value=" + _loc4_);
         soundSystem.driver.setEventParameter(_loc3_,_loc2_,_loc4_);
      }
      
      private function shellFuncAlert(param1:CmdExec) : void
      {
         var _loc2_:AlertOrientationType = Enum.parse(AlertOrientationType,param1.param[1]) as AlertOrientationType;
         var _loc3_:AlertStyleType = Enum.parse(AlertStyleType,param1.param[2]) as AlertStyleType;
         var _loc5_:String = param1.param[3];
         var _loc6_:String = param1.param[4];
         var _loc4_:Alert = Alert.create(0,_loc5_,_loc6_,"Proving Grounds",null,_loc2_,_loc3_,null);
         alerts.addAlert(_loc4_);
      }
      
      private function shellFuncSkirmish(param1:CmdExec) : void
      {
         var _loc4_:Array = param1.param;
         if(_loc4_.length < 2)
         {
            logger.error("Usage: " + _loc4_[0] + " <scene>");
            return;
         }
         var _loc3_:StateData = fsm.current ? fsm.current.data : new StateData();
         var _loc5_:String = _loc4_[1];
         var _loc2_:SceneListItemDef = sceneListDef.fetch(_loc5_);
         if(_loc2_)
         {
            _loc3_.setValue(GameStateDataEnum.SCENE_URL,_loc2_.url);
            _loc3_.setValue(GameStateDataEnum.LOCAL_TIMER_SECS,0);
            _loc3_.removeValue(GameStateDataEnum.CONVO);
            _loc3_.removeValue(GameStateDataEnum.HAPPENING_ID);
            _loc3_.removeValue(GameStateDataEnum.MATCH_RESOLUTION_CONTINUE_ONLY);
            _loc3_.removeValue(GameStateDataEnum.BATTLE_BUCKET);
            _loc3_.removeValue(GameStateDataEnum.BATTLE_SPAWN_TAGS);
            _loc3_.setValue(GameStateDataEnum.LOCAL_PARTY,accountInfo.legend.party.getEntityListDef());
            fsm.transitionTo(SceneLoadState,_loc3_);
         }
         else
         {
            logger.error("Invalid scene: " + _loc5_);
         }
      }
      
      private function shellFuncSteamCheckOverlay(param1:CmdExec) : void
      {
         var _loc4_:Array = param1.param;
         var _loc3_:Boolean = steamworks.SteamUtils_IsOverlayEnabled();
         var _loc2_:Boolean = steamworks.SteamUtils_BOverlayNeedsPresent();
         logger.info("Overlay enabled=" + _loc3_ + ", needsPresent=" + _loc2_);
      }
      
      private function shellFuncSteamActivateOverlay(param1:CmdExec) : void
      {
         var _loc3_:Array = param1.param;
         var _loc2_:String = _loc3_[1];
         steamworks.SteamFriends_ActivateGameOverlay(_loc2_);
      }
      
      private function shellFuncSteamUserActivateOverlay(param1:CmdExec) : void
      {
         var _loc4_:Array = param1.param;
         var _loc3_:String = _loc4_[1];
         var _loc2_:String = _loc4_[2];
         steamworks.SteamFriends_ActivateGameOverlayToUser(_loc3_,_loc2_);
      }
      
      private function shellFuncSteamWebActivateOverlay(param1:CmdExec) : void
      {
         var _loc3_:Array = param1.param;
         var _loc2_:String = _loc3_[1];
         steamworks.SteamFriends_ActivateGameOverlayToWebPage(_loc2_);
      }
      
      private function shellFuncSteamStoreActivateOverlay(param1:CmdExec) : void
      {
         var _loc3_:Array = param1.param;
         var _loc4_:int = int(_loc3_[1]);
         var _loc2_:int = int(_loc3_[2]);
         steamworks.SteamFriends_ActivateGameOverlayToStore(_loc4_,_loc2_);
      }
      
      private function shellFuncMarket(param1:CmdExec) : void
      {
         pageManager.showMarketplace(true,null,null,null);
      }
      
      private function shellFuncVideo(param1:CmdExec) : void
      {
         if(runMode.developer)
         {
            fsm.current.data.setValue(GameStateDataEnum.VIDEO_URL,param1.param[1]);
            fsm.transitionTo(VideoQueueState,fsm.current.data);
         }
      }
      
      private function shellFuncVtut1(param1:CmdExec) : void
      {
         fsm.transitionTo(VideoTutorial1State,fsm.current.data);
      }
      
      private function shellFuncVtut2(param1:CmdExec) : void
      {
         fsm.transitionTo(VideoTutorial2State,fsm.current.data);
      }
      
      private function shellFuncEndTutorial(param1:CmdExec) : void
      {
         if(accountInfo.tutorial)
         {
            fsm.transitionTo(TutorialEndState,fsm.current.data);
         }
      }
      
      private function shellFuncTt(param1:CmdExec) : void
      {
         var _loc5_:String = null;
         var _loc6_:TutorialTooltipAlign = null;
         var _loc8_:TutorialTooltipAnchor = null;
         var _loc7_:Number = NaN;
         var _loc2_:String = null;
         var _loc4_:Boolean = false;
         var _loc3_:Boolean = false;
         if(runMode.developer)
         {
            _loc5_ = param1.param[1];
            _loc6_ = Enum.parse(TutorialTooltipAlign,param1.param[2]) as TutorialTooltipAlign;
            _loc8_ = Enum.parse(TutorialTooltipAnchor,param1.param[3]) as TutorialTooltipAnchor;
            _loc7_ = Number(param1.param[4]);
            _loc2_ = param1.param[5];
            _loc4_ = BooleanVars.parse(param1.param[6]);
            _loc3_ = BooleanVars.parse(param1.param[7]);
            tutorialLayer.createTooltip(_loc5_,_loc6_,_loc8_,_loc7_,_loc2_,_loc4_,_loc3_,0);
         }
      }
      
      private function shellFuncDialog(param1:CmdExec) : void
      {
         var _loc2_:IGuiDialog = gameGuiContext.createDialog();
         _loc2_.openDialog("This is the text","This is the body","OK",null);
      }
      
      private function shellFuncTourneyJoin(param1:CmdExec) : void
      {
         var c:CmdExec = param1;
         var tourney_id:int = int(c.param[1]);
         gameGuiContext.joinTourney(tourney_id,function():void
         {
            logger.info("join tourney callback");
         });
      }
      
      private function shellFuncAssembleHeroes(param1:CmdExec) : void
      {
         fsm.transitionTo(AssembleHeroesState,fsm.current.data);
      }
      
      private function shellFuncRtfDebug(param1:CmdExec) : void
      {
         Op_WaitForActionComplete.DEBUG_WAIT = !Op_WaitForActionComplete.DEBUG_WAIT;
         logger.debugEnabled = true;
         logger.info("Op_WaitForActionComplete.DEBUG_WAIT " + Op_WaitForActionComplete.DEBUG_WAIT);
      }
      
      private function shellFuncDisplayList(param1:CmdExec) : void
      {
         var _loc2_:String = param1.param[1];
         var _loc3_:int = int(param1.param[2]);
         logger.info(tutorialLayer.printDisplayList(_loc2_,_loc3_));
      }
      
      public function updateGameConfig(param1:int) : void
      {
         var _loc2_:Boolean = false;
         if(ready)
         {
            fsm.update(param1);
            _loc2_ = soundSystem.driver.systemUpdate();
            steamworks.SteamAPI_RunCallbacks();
            tutorialLayer.update();
            pageManager.update(param1);
         }
      }
      
      public function get gameServerUrl() : String
      {
         return _gameServerUrl;
      }
      
      public function set gameServerUrl(param1:String) : void
      {
         _gameServerUrl = param1;
      }
      
      private function setupHosts() : void
      {
         logger.info("CONFIG HOSTS buildRelease=" + _buildRelease);
      }
      
      public function get buildRelease() : String
      {
         return _buildRelease;
      }
      
      public function set buildRelease(param1:String) : void
      {
         _buildRelease = param1;
         setupHosts();
      }
      
      public function get kioskMode() : Boolean
      {
         return runMode == RunMode.KIOSK;
      }
      
      public function get betaMode() : Boolean
      {
         return runMode == RunMode.BETA;
      }
      
      public function checkShowNews() : void
      {
         if(!_accountInfo || !globalPrefs)
         {
            return;
         }
         if(_accountInfo.tutorial || !_accountInfo.completed_tutorial)
         {
            return;
         }
         if(_accountInfo.login_count <= 1)
         {
            return;
         }
         if(!pageManager)
         {
            return;
         }
         var _loc1_:Date = globalPrefs.getPref("news_date");
         var _loc2_:Date = news.getLastDate();
         if(!_loc1_ || _loc2_ && _loc1_.date < _loc2_.date)
         {
            showNews();
         }
      }
      
      public function showNews() : void
      {
         // PATCH (#377): with no news there is nothing to show. The stock game opened an empty window here,
         // by itself after signing in and from the options panel's News button, and saved an empty date,
         // so the window came back at the next launch.
         if(news.entries.length == 0)
         {
            logger.info("GameConfig.showNews: no news to show");
            return;
         }
         var _loc1_:Date = globalPrefs.getPref("news_date");
         var _loc3_:Date = news.getLastDate();
         globalPrefs.setPref("news_date",_loc3_);
         var _loc2_:int = news.findFirstIndexAfterDate(_loc1_);
         pageManager.showNews(news,_loc2_);
      }
   }
}

