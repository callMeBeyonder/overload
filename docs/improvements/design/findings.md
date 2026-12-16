# Design findings

**1. Don't let the system navigation bar cover the bottom of scrollable lists**

the last item of scrollable lists gets obscured by the system navigation bar. Leave space as tall as that bar at the end of the list so the last item has a breathing room against the bar.

Link: https://flutterpro.design/details/md/safe-area-replacement

**2. Make horizontal lists feel scrollable**

a horizontal scrollable list might not always signal that it's scrollable. Especially when the visible content just fits the view and no item is cut in half. Fading the edge hints users that there's more and they can scroll it.

Link: https://flutterpro.design/details/md/shader-mask

**3. Add haptic feedback to key moments**

the app feels flat when taps and results happen in silence. A subtle haptic vibration on a tab switch, a successful submit or an error makes the app feel responsive in the hand.

Link: https://flutterpro.design/details/md/haptic-feedback

**4. Scroll the tapped tab fully into view**

in a tab bar, when the user taps a tab that is only half visible, it should scroll fully into view.

Link: https://flutterpro.design/details/md/tab-visibility

**5. Let horizontal lists reach the screen edges**

when the page's scrollable has horizontal padding, horizontal lists inside get clipped at the edges instead of sliding past them. The list should reach the edges and carry its own padding.

Link: https://flutterpro.design/details/md/horizontal-list-padding

**6. Unfocus the text field before opening a modal**

opening a modal while a text field is focused brings the keyboard back when the modal closes, even though the user was done typing. Unfocus before opening and it stays away.

Link: https://flutterpro.design/details/md/unfocus-before-modal

**7. Don't let amount fields go over the limit**

when a text field has an amount limit, letting the user type past it and then showing an error is needless friction. A field that simply never accepts more than the limit is better.

Link: https://flutterpro.design/details/md/max-amount-formatter
