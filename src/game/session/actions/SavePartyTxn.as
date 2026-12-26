package game.session.actions
{
   import engine.core.http.HttpJsonAction;
   import engine.core.http.HttpRequestMethod;
   import engine.core.logging.ILogger;
   import engine.session.Credentials;

   /**
    * New (#91): stores a named party in one of the five slots, replacing what was there. Not re-sent when
    * it fails: a late second try could overwrite a newer save.
    */
   public class SavePartyTxn extends HttpJsonAction
   {
      public static const PATH:String = "services/roster/parties/save";

      public function SavePartyTxn(credentials:Credentials, callback:Function, logger:ILogger, slot:int, partyName:String, party:Array)
      {
         super(PATH + credentials.urlCred,HttpRequestMethod.POST,{
            "slot":slot,
            "name":partyName,
            "party":party
         },callback,logger);
      }

      override protected function handleJsonResponseProcessing() : void
      {
         consumedTxn = true;
      }
   }
}
