import Quickshell
import qs.Services
import "Bar"

Scope {
  // touch the theme service so the saved theme is applied at startup
  property string theme: Themes.current

  Bar {}
}
