package engine.core.logging
{
   import flash.utils.getTimer;

   public class Logger implements ILogger
   {

      private var _name:String;

      private var targets:Vector.<ILogTarget> = new Vector.<ILogTarget>();

      private var _debugEnabled:Boolean = false;

      private var _frameNumber:int = 0;

      public function Logger(param1:String)
      {
         super();
         this._name = param1;
      }

      // PATCH (#64, #95): debug, info and error are the only way a line reaches the log file, so
      // each takes secrets and personal details out here, before any target sees the text.
      public function debug(param1:String) : void
      {
         var _loc2_:int = 0;
         if(!param1)
         {
            return;
         }
         if(_debugEnabled)
         {
            param1 = LogPrivacy.scrub(param1);
            _loc2_ = getTimer();
            for each(var _loc3_ in targets)
            {
               _loc3_.debug(this,_loc2_,param1);
            }
         }
      }

      public function info(param1:String) : void
      {
         if(!param1)
         {
            return;
         }
         param1 = LogPrivacy.scrub(param1);
         var _loc2_:int = getTimer();
         for each(var _loc3_ in targets)
         {
            _loc3_.info(this,_loc2_,param1);
         }
      }

      public function error(param1:String) : void
      {
         if(!param1)
         {
            return;
         }
         param1 = LogPrivacy.scrub(param1);
         var _loc2_:int = getTimer();
         for each(var _loc3_ in targets)
         {
            _loc3_.error(this,_loc2_,param1);
         }
      }

      public function addTarget(param1:ILogTarget) : ILogger
      {
         if(!param1)
         {
            throw new ArgumentError("null target");
         }
         targets.push(param1);
         return this;
      }

      public function get debugEnabled() : Boolean
      {
         return _debugEnabled;
      }

      public function set debugEnabled(param1:Boolean) : void
      {
         _debugEnabled = param1;
      }

      public function get name() : String
      {
         return _name;
      }

      public function get frameNumber() : int
      {
         return _frameNumber;
      }

      public function set frameNumber(param1:int) : void
      {
         _frameNumber = param1;
      }
   }
}
