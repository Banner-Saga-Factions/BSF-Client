package game.session.actions
{
   import engine.core.http.HttpJsonAction;
   import engine.core.http.HttpRequestMethod;
   import engine.core.logging.ILogger;
   import engine.session.Credentials;

   /** New (#91): empties one saved-party slot. Not re-sent when it fails, for SavePartyTxn's reason. */
   public class DeletePartyTxn extends HttpJsonAction
   {
      public static const PATH:String = "services/roster/parties/delete";

      public function DeletePartyTxn(credentials:Credentials, callback:Function, logger:ILogger, slot:int)
      {
         super(PATH + credentials.urlCred,HttpRequestMethod.POST,{"slot":slot},callback,logger);
      }

      override protected function handleJsonResponseProcessing() : void
      {
         consumedTxn = true;
      }
   }
}
