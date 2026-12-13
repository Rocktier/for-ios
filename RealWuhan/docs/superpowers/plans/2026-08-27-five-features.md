# Five New Features — Implementation Plan

## A. 汇率换算 (Currency Converter)
- **Type**: Interactive tool
- **Files**: 1 new (CurrencyConverterView.swift), 0 new models (inline data)
- **Integration**: Survival tab, new section
- **Description**: List of 15 major currencies with CNY exchange rates. User taps a currency to see rate, pastes or enters CNY amount, sees converted result. Static rates bundled in-app.

## B. 活动日历 (Events Calendar)
- **Type**: Static content, JSON
- **Files**: 2 new (EventsCalendarModel.swift, EventsCalendarView.swift), 1 JSON (events.json)
- **Integration**: Survival tab, new section
- **Description**: Month-by-month events in Wuhan — festivals, cultural events, seasonal activities.

## C. 行李清单 (Packing Checklist)
- **Type**: Interactive tool, UserDefaults persistence
- **Files**: 1 new (PackingChecklistView.swift)
- **Integration**: Survival tab, new section
- **Description**: Interactive checklist with categories (Documents, Clothing, Electronics, Toiletries, Health, Misc). Checkboxes persist via UserDefaults. Season presets.

## D. 文化贴士 (Culture Tips)
- **Type**: Static content, JSON
- **Files**: 2 new (CultureTipsModel.swift, CultureTipsView.swift), 1 JSON (culture-tips.json)
- **Integration**: Survival tab, new section
- **Description**: Social etiquette, taboos, gift-giving, dining customs, bargaining, face culture.

## E. 紧急联系 (Emergency Contacts)
- **Type**: Expand existing section
- **Files**: 1 modified (SurvivalView.swift emergency section)
- **Integration**: Expand existing Emergency section with hospitals, embassies, pharmacies
- **Description**: Add hospitals with English-speaking staff, embassy contacts, pharmacy info to the existing Emergency section.

## Order of Implementation
1. E (simplest — just expand existing section)
2. A (simple interactive tool)
3. C (interactive checklist)
4. B (content + JSON)
5. D (content + JSON)