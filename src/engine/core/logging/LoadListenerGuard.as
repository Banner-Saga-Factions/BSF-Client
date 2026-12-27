package engine.core.logging
{
   import flash.events.Event;

   /**
    * LoadListenerGuard — NEW FILE (not in original decompile). BSF patch (#125).
    *
    * In the packaged game nobody hears an error in a listener on a finished load (a picture or a
    * screen): docs/architecture.md, "Who hears an error that nothing caught". So the resource
    * registers a wrapper in place of each such listener. The wrapper tells UncaughtErrorWatcher
    * about the error and throws the same error again, so what happens next is as before. LIMIT:
    * when the load had already finished, addResourceListener calls the listener without it.
    *
    * Each resource has a guard of its own, which knows the wrapper of each listener: removing a
    * listener has to remove its wrapper. A removed listener is forgotten, because a picture can
    * outlive the screens that waited for it.
    *
    * tests/log-privacy.test.js runs this source as JavaScript with the type labels removed. Keep
    * to what both languages share: no `for each`, no `as`, no Vector, no Dictionary.
    */
   public class LoadListenerGuard
   {

      private var _listeners:Array = [];

      private var _wrappers:Array = [];

      /** What to register for this listener. Only an ordinary "complete" listener gets a wrapper: a
       *  weakly held one would lose it at once, and an empty one must still be refused. */
      public function adding(type:String, listener:Function, useCapture:Boolean, weak:Boolean) : Function
      {
         if(type != "complete" || useCapture || weak || listener == null)
         {
            return listener;
         }
         var at:int = _listeners.indexOf(listener);
         if(at < 0)
         {
            at = _listeners.length;
            _listeners.push(listener);
            _wrappers.push(wrap(listener));
         }
         return _wrappers[at];
      }

      /** What to remove for this listener. */
      public function removing(type:String, listener:Function, useCapture:Boolean) : Function
      {
         var at:int = type == "complete" && !useCapture ? _listeners.indexOf(listener) : -1;
         if(at < 0)
         {
            return listener;
         }
         var wrapper:Function = _wrappers[at];
         _listeners.splice(at,1);
         _wrappers.splice(at,1);
         return wrapper;
      }

      private static function wrap(listener:Function) : Function
      {
         return function(event:Event):void
         {
            try
            {
               listener(event);
            }
            catch(thrown:*)
            {
               UncaughtErrorWatcher.note(thrown);
               throw thrown;
            }
         };
      }
   }
}
