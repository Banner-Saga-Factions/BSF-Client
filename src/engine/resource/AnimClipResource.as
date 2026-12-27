package engine.resource
{
   import engine.anim.def.AnimClipDef;
   import engine.anim.def.AnimClipDefVars;
   import engine.anim.view.AnimClip;
   import engine.anim.view.AnimClipSprite;
   import engine.core.logging.LoadListenerGuard;
   import engine.core.util.StringUtil;
   import engine.resource.def.DefResource;
   import engine.resource.loader.IResourceLoader;
   import engine.resource.loader.URLResourceLoader;
   
   /**
    * PATCH (BSF-Client #125): see DisplayResource. This class has another parent, so it needs its own.
    * The rest is the shipped file.
    */
   public class AnimClipResource extends DefResource
   {
      
      // PATCH (#125): notes an error in a listener for a finished load.
      private var _loadListenerGuard:LoadListenerGuard = new LoadListenerGuard();
      
      public var clipDef:AnimClipDef;
      
      public var movieClipResource:MovieClipResource;
      
      public function AnimClipResource(param1:String, param2:ResourceManager, param3:Function = null)
      {
         super(param1,param2,param3 != null ? param3 : binaryLoaderFactory);
         if(!StringUtil.endsWith(param1,".clip"))
         {
            throw new ArgumentError("Bad clip url");
         }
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
      
      private function binaryLoaderFactory(param1:String, param2:Function) : IResourceLoader
      {
         return new URLResourceLoader(param1,param2,logger,true,true);
      }
      
      override protected function internalOnLoadComplete() : void
      {
         super.internalOnLoadComplete();
         if(jo)
         {
            clipDef = new AnimClipDefVars(jo,logger);
            addChild(clipDef.url,MovieClipResource);
         }
      }
      
      override protected function internalOnLoadedAllComplete() : void
      {
         if(clipDef)
         {
            movieClipResource = resourceManager.getResource(clipDef.url,MovieClipResource) as MovieClipResource;
         }
      }
      
      override public function get error() : Boolean
      {
         return super.error || movieClipResource && movieClipResource.error;
      }
      
      override internal function unload() : void
      {
         if(null != movieClipResource)
         {
            resourceManager.releaseResource(movieClipResource);
            movieClipResource = null;
         }
         super.unload();
      }
      
      public function get animClipSprite() : AnimClipSprite
      {
         var _loc1_:AnimClip = clip;
         return new AnimClipSprite(_loc1_,movieClipResource,this.logger,false);
      }
      
      override public function get resource() : *
      {
         var _loc1_:AnimClipSprite = null;
         if(clipDef)
         {
            _loc1_ = animClipSprite;
            _loc1_.clip.start(0);
            _loc1_.driving = true;
            return _loc1_;
         }
         return null;
      }
      
      public function get clip() : AnimClip
      {
         return new AnimClip(clipDef,null,null,logger);
      }
   }
}

