package engine.resource
{
   import engine.core.logging.LoadListenerGuard;
   import engine.resource.loader.DisplayResourceLoader;
   import engine.resource.loader.IDisplayResourceLoader;
   
   /**
    * PATCH (BSF-Client #125): in the packaged game nobody hears an error in code that runs because a
    * picture or a screen has just finished loading. LoadListenerGuard notes it for the log. This
    * class is the parent of MovieClipResource, SwfResource and BitmapResource. The change cannot
    * go in Resource itself: the sound add-on's copy replaces that one.
    * The rest is the shipped file.
    */
   public class DisplayResource extends Resource
   {
      
      // PATCH (#125): notes an error in a listener for a finished load.
      private var _loadListenerGuard:LoadListenerGuard = new LoadListenerGuard();
      
      public function DisplayResource(param1:String, param2:ResourceManager, param3:Function)
      {
         super(param1,param2,null != param3 ? param3 : defaultLoaderFactory);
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
      
      private function defaultLoaderFactory(param1:String, param2:Function) : IDisplayResourceLoader
      {
         return new DisplayResourceLoader(param1,param2,logger);
      }
      
      public function get displayLoader() : IDisplayResourceLoader
      {
         return loader as IDisplayResourceLoader;
      }
   }
}

