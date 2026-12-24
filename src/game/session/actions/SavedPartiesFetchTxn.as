package game.session.actions
{
   import engine.core.http.HttpJsonAction;
   import engine.core.http.HttpRequestMethod;
   import engine.core.logging.ILogger;
   import engine.session.Credentials;

   /** New (#91): asks the server for the player's saved parties. Not re-sent when it fails: the panel says so. */
   public class SavedPartiesFetchTxn extends HttpJsonAction
   {
      public static const PATH:String = "services/roster/parties";

      public function SavedPartiesFetchTxn(credentials:Credentials, callback:Function, logger:ILogger)
      {
         super(PATH + credentials.urlCred,HttpRequestMethod.GET,null,callback,logger);
      }

      override protected function handleJsonResponseProcessing() : void
      {
         consumedTxn = true;
      }
   }
}
