package engine.battle.def
{
   import engine.anim.def.AnimLibrary;
   import engine.anim.def.AnimLibraryVars;
   import engine.battle.ability.effect.model.BattleFacing;
   import engine.core.logging.LoadListenerGuard;
   import engine.resource.AnimClipResource;
   import engine.resource.Resource;
   import engine.resource.ResourceManager;
   import engine.resource.def.DefResource;
   
   /**
    * PATCH (BSF-Client #125): see DisplayResource. This class has another parent, so it needs its own.
    * The rest is the shipped file.
    */
   public class IsoAnimLibraryResource extends DefResource
   {
      
      // PATCH (#125): notes an error in a listener for a finished load.
      private var _loadListenerGuard:LoadListenerGuard = new LoadListenerGuard();
      
      private var _library:AnimLibrary;
      
      public function IsoAnimLibraryResource(param1:String, param2:ResourceManager, param3:Function)
      {
         super(param1,param2,param3);
      }
      
      // PATCH begin (#125)
      override public function addEventListener(param1:String, param2:Function, param3:Boolean = false, param4:int = 0, param5:Boolean = false) : void
      {
         super.addEventListener(param1,_loadListenerGuard.adding(param1,param2,param3,param5),param3,param4,param5);
      }
      
      override public function removeEventListener(param1:String, param2:Function, param3:Boolean = false) : void
      {
         super.removeEventListener(param1,_loadListenerGuard.removing(param1,param2,param3),param3);
      }
      // PATCH end
      
      override protected function internalOnLoadComplete() : void
      {
         super.internalOnLoadComplete();
         if(jo)
         {
            _library = new AnimLibraryVars(jo,BattleFacing,logger,null,null);
            if(_library.errors)
            {
               throw new ArgumentError("Anim Library had errors " + url);
            }
            _library.resolve(resourceManager);
            for each(var _loc1_ in _library.resourceGroup.resources)
            {
               addChild(_loc1_.url,AnimClipResource);
            }
         }
      }
      
      public function get library() : AnimLibrary
      {
         return _library;
      }
   }
}

