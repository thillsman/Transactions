<!-- Created by Tyler Hillsman on 12/02/26. -->
# macOS design

Reviewed against Apple's Human Interface Guidelines on December 2, 2026.

- Use an AppKit window frame with standard close, minimize, zoom, resizing and full-screen behavior. The window title identifies the selected project. The menu bar's detachable feed is a complex utility view; simpler commands remain native menus.
- Put refresh and search in the real window toolbar. Search is trailing and uses NSSearchToolbarItem. Provide all toolbar actions in the menu bar, including standard Edit commands, Find, Window actions and Help.
- Put app settings in a separate Settings window, opened from the app menu with Command-Comma. General settings don't block the feed.
- Keep filters with their results. Use standard Mac menu controls; wrap them as the window narrows. Country and version selection update results without a blocking sheet. Short, staged custom date/price input uses a sheet.
- Expanding a filter from the menu bar first opens the regular window to avoid stacked popovers.
- Use AppKit's custom detached-window delegate with separate view controllers for the popover and standard window, backed by one transaction model. This keeps filters and live results synchronized without using the default floating panel. Respect system appearance, accent color, Reduce Motion, and system text styles. Status uses text and a symbol as well as color.
- Use an auxiliary sign-in window sized for the provider's desktop page. It observes first-party cookies, verifies feed access and closes before presenting the dashboard. The official CLI keeps its browser OAuth flow.

Apple's preferred web authentication API is ASWebAuthenticationSession. On Mac it uses the default browser and completes via a provider callback. No supported callback for RevenueCat's private transaction feed has been established; the CLI's OAuth token was rejected by the private endpoint in testing. The embedded sign-in window is therefore a scoped fallback, not a claim that embedded authentication is preferable.

Sources: [Designing for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos), [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [Settings](https://developer.apple.com/design/human-interface-guidelines/settings), [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields), [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers), [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [ASWebAuthenticationSession](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession), [RevenueCat CLI setup](https://www.revenuecat.com/docs/tools/cli/setup).
