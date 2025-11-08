#RebaseToken.sol
 - mint
   - user can mint tokens before minting new tokens we are checking any prvs intrest which is accumulated ? if "yes" from that we are calling _mintAccuredIntrest which can check the user balance include intrest and return the value with intrest.
 
 - _mintAccuredIntrest
   - this is the function which help us to acculumate pending intrest reward before any onchain activity.

 - balanceOf
   - this func is a view func which can return the balance of the user include intrest.