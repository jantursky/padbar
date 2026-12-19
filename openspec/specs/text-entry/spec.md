# text-entry Specification

## Purpose
Lets the Mac type text into the focused text field on a TV, on Android TV and Google TV devices other than the SHIELD, by keeping the TV's input-method counters in step with what the TV reports.

## Requirements

### Requirement: Text follows the TV's input counters
The app SHALL track the input-method counters the TV reports while a field is focused, and SHALL use the latest values for each text edit.

#### Scenario: Counters change after the field is focused
- **WHEN** the TV reports new input counters after a text field was focused
- **THEN** the next text edit uses the newest counters, not the first ones seen

#### Scenario: Text typed after a second field is focused
- **WHEN** the user types text, then focuses a different field on the TV, then types again
- **THEN** the second text is sent with the counters of the second field

### Requirement: Text can insert or replace the focused field
The app SHALL insert text at the cursor by default, and SHALL offer a replace mode that sets the whole field content.

#### Scenario: Default insert
- **WHEN** text is sent without a mode
- **THEN** the text is inserted at the cursor, as in version 1.0.x

#### Scenario: Replace mode
- **WHEN** text is sent in replace mode
- **THEN** the focused field's content becomes the sent text

### Requirement: Empty text is not sent
The app SHALL NOT send a text edit when the text is empty.

#### Scenario: Empty string
- **WHEN** an empty string is sent in either mode
- **THEN** no message is sent to the TV

### Requirement: Compatibility is reported as tested or untested
The documentation SHALL list which TV models text entry was tested on, and SHALL mark any other model as untested.

#### Scenario: Untested model listed
- **WHEN** the supported devices table is read
- **THEN** every model without hardware testing for text entry is marked untested
