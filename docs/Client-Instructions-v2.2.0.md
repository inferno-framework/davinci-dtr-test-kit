# Da Vinci DTR Test Kit: Payer Client v2.2.0 Testing Instructions

## Overview

During the execution of the DTR client suite, Inferno will act as a payer
server making Questionnaires available to the client for it to retrieve
and use to demonstrate their ability to render, populate, and complete Questionnaires.

### Minimum requirements

At minimum to execute the DTR client tests, systems must support 
SMART Backend Services and specifically be able to
1. Provide a JWKS Set used to sign token request JWTs
1. Request an access token using SMART Backend Services
1. Send that access token as a bearer token in the Authorization header
   on DTR requests to Inferno.

### Tester inputs

For some tests, Inferno uses fixed Questionnaires to elicit a demonstration
of specific features in a controlled way. These tests require minimal tester
input and are described in the [_Inferno-provided Questionnaire Tests Exection_](#inferno-provided-questionnaire-tests-execution)
section below. However, demonstration of other features requires testers
to provide their own Questionnaires for Inferno to send to them, which requires
significantly more up-front information from the tester. Execution details for these
tests are described in the  [_Tester-provided Questionnaire Tests Exection_](#tester-provided-questionnaire-tests-execution)
section below. Additionally, see
- **[Controlling Simulated DTR Client Responses](https://github.com/inferno-framework/davinci-dtr-test-kit/wiki/Controlling-Simulated-Responses)**: 
   provides details on how to provide those details.
- **[Running Suites Against Each Other_ page](https://github.com/inferno-framework/davinci-dtr-test-kit/wiki/Running-Suites-Against-Each-Other)**:
   contains instructions on how to run the client and server suites against each other.
   Those presets may have additional example Questionnaires that can be used.

## Registration Test Execution

During group "1 Client Registration", the client system will
1. Optionally provide a client id for Inferno use when registering the
   client system. If not provided, Inferno will generate a client id
   for use during the session.
2. Provide the JWKS as a url or raw JSON.

Inferno will then check the JWKS and ask the tester to verify that
the client has been set up to communicate with Inferno's FHIR
server using SMART Backend Services.

## Inferno-provided Questionnaire Tests Execution

Inferno provides fixed Questionnaires to demonstrate the following workflows that
DTR clients must support:
- Standard Questionnaires
- Adaptive Questionnaires

These groups must be executed after the group "1 Client Registration". In each
case, testers don't need to provide any additional inputs up front. Once
they start the test run, Inferno will display a "User Action Required" dialog
asking them to initiate requests for Questionnaires and to tell Inferno when
all Questionnaires have been completed. Once they have done so, Inferno will
ask them to confirm that
1. They were able to render faithfully all features of the returned Questionnaire
   as described in the DTR IG.
2. Each completed Questionnaire has been stored for later use.

Inferno requires this confirmation because it cannot see or evaluate the UI used
to display and interact with the Questionnaire. However, it can and does check
the client's requests and Inferno's simulated responses for conformance to
DTR profiles and requirements.

The Standard Questionnaire and Coverage Information groups replace this general
confirmation with specific visual inspections, described below.

## Standard Questionnaire Tests Execution

The "Standard Questionnaire" group checks that the client can complete a standard
(not adaptive) Questionnaire. It must be executed after the group "1 Client
Registration". Inferno always returns its Standard Questionnaire, which
has five questions, each labeled with what it demonstrates:
1. **Last Name (pre-populated)**: required, pre-populated with the patient's last name using
   an `initialExpression`.
2. **First Name (choose from candidates)**: required, offers the patient's given names as
   candidates using a `candidateExpression`.
3. **Full Name (calculated)**: read-only, calculated from the first and last name answers using
   a `calculatedExpression`.
4. **Add a Comment?**: enables the next question when answered yes.
5. **Comment (required when enabled, at least 5 characters)**: required once it is enabled, with a
   minimum length of 5 characters.

All expressions are FHIRPath, so no CQL Libraries are needed. Testers must launch DTR for a
Patient that has a recorded first (given) and last name.

In the first "User Action Required" dialog, testers launch DTR so that the client requests the
Questionnaire. Inferno continues automatically as soon as it receives the `$questionnaire-package`
request. Testers then keep the form open and, in four visual inspection dialogs, follow the steps
given and confirm, true or false, that:
1. Last Name was pre-populated and the patient's given names were offered as First Name
   candidates.
2. Full Name was calculated when a First Name candidate was chosen, and updated when a different
   first name was typed in.
3. Comment was displayed when Add a Comment? was answered yes and hidden when it was answered no.
4. Comment was flagged while it was empty or shorter than 5 characters, the form could not be
   marked as complete until it was valid, and the DTR client then let the user mark the form as
   complete rather than doing so automatically.

Reporting that the DTR client did not behave as expected fails only that test, and Inferno still
evaluates the `$questionnaire-package` request and response. If no Questionnaire was returned,
for example because the request was rejected, the visual inspections skip and the request and
response validation tests report the problem.

## Pre-populated Answers and Answer Origin Tests Execution

Group "2.3 Pre-populated Answers and Answer Origin" checks that the client can
pre-populate answers without user intervention and records the source of each answer
using the `information-origin` extension in the QuestionnaireResponse. The group must be executed
after the group "1 Client Registration". Inferno always returns its answer origin
Questionnaire, an adaptive Questionnaire with three required questions, all returned
through the first $next-question:
1. **Last Name (don't change)**: pre-populated with the patient's last name using FHIRPath.
2. **Preferred First Name (update)**: pre-populated with the patient's first name using FHIRPath.
3. **New Information (add details)**: not pre-populated.

No CQL Libraries are needed. Testers must launch DTR for a Patient that has a recorded
first and last name.

In the "User Action Required" dialog, testers retrieve the Questionnaire, leave Last Name
as it is, change Preferred First Name, fill in New Information, and save the completed
QuestionnaireResponse. Testers then attest whether the fields were changed as described:
choosing **false** fails the interaction, but Inferno still evaluates the requests that were
made. Inferno then asks testers to confirm that the client did not require the user to
explicitly review, acknowledge, or confirm the pre-populated answers.

If the Questionnaire was not completed, the answer origin check fails, but it still reports on
the answers in the most recent QuestionnaireResponse the client sent.

From the $next-question request that completed the Questionnaire, Inferno checks that
the `information-origin` source is `auto-client` for Last Name, `override` for Preferred
First Name, and `manual` for New Information, and that the two answers the user entered
have an `author` with a `practitioner` reference identifying the user.

## Resume a Questionnaire Tests Execution

Group "2.4 Resume a Questionnaire" checks that the client can save an in-progress
QuestionnaireResponse and resume it later. It must be executed after the group
"1 Client Registration". Inferno always returns its Resume Questionnaire, an adaptive
Questionnaire with three required questions. Inferno returns each question through
$next-question once the previous one is answered.

Inferno displays two "User Action Required" dialogs:
1. In the first, testers retrieve the Questionnaire and answer question 1, which gets
   question 2. Without answering question 2, they save the in-progress
   QuestionnaireResponse and close DTR.
2. In the second, testers relaunch DTR from the saved QuestionnaireResponse. The
   client should call $questionnaire-package with the `changedsince` parameter,
   and Inferno responds that nothing has changed. Testers then answer question 2,
   which gets question 3, answer question 3, and save the completed
   QuestionnaireResponse.

In each dialog, testers attest whether they completed the step as described. Attesting
false fails that test, and Inferno still checks the requests made. If testers attest
false in the first dialog, there is nothing to resume, so Inferno skips the second.

Inferno then asks testers to confirm the same points as in groups 2.1 and 2.2.

From the $next-question requests, Inferno checks that question 1 was answered before
saving and question 2 was not, and that after resuming, the requests still carried the
answer to question 1 and the QuestionnaireResponse was completed. Inferno also checks
that the resumed $questionnaire-package request included a valid `changedsince`
timestamp.

## Coverage Information Tests Execution

Group "2.5 Coverage Information" checks that the client handles the coverage
information a payer returns on a completed adaptive QuestionnaireResponse. It must be
executed after the group "1 Client Registration". Inferno always returns its Coverage
Information Questionnaire, an adaptive Questionnaire with a single required question.
Inferno's simulated payer has determined that the prior authorization requirements for
the order are satisfied, so the question asks whether the prior authorization number
should be issued. When it is answered, Inferno marks the QuestionnaireResponse
`completed` and adds a `coverage-information` extension saying that the order is
covered. If the answer is Yes, the extension also says that prior authorization is
satisfied and includes the prior authorization number.

Testers must launch DTR for an order, so that the client sends a DeviceRequest,
MedicationRequest, NutritionOrder, ServiceRequest, Encounter, or Appointment with an id
in the `order` parameter of `$questionnaire-package`. Inferno returns the Questionnaire
only for such requests, and links the order to the QuestionnaireResponse in its
`context` extension. Otherwise, Inferno responds with an OperationOutcome explaining
that an order is needed.

In the "User Action Required" dialog, testers launch DTR, answer Yes to the question,
and continue the form until it is complete, then click the link to continue. Testers
then keep the DTR client open and, in two visual inspection dialogs, follow the steps
given and confirm, true or false, that:
1. After the completed QuestionnaireResponse is saved, the order shows the coverage
   information Inferno returned. The dialog lists its details.
2. The DTR client lets the user flag the prior authorization number as not valid.

Reporting that the DTR client did not behave as expected fails only that test, and
Inferno still checks that the Questionnaire was completed, that the client launched DTR
for an order, and that the `$questionnaire-package` and `$next-question` requests and
responses are conformant. The visual inspections skip if Inferno did not return what
they inspect: both skip when DTR was launched without an order, and the second skips
when the question was answered No, because no prior authorization number was returned.
Whether the client replaces or adds to coverage information already on the order is not
tested by this group.

## Error Handling Tests Execution

The "Error Handling" group checks how the client handles a problem with a
Questionnaire. It must be executed after the group "1 Client Registration". In
its "CQL Error Handling" group, Inferno returns a two-stage adaptive
Questionnaire: it asks for one manually entered answer and then, in the next
`$next-question` response, delivers a required item with malformed CQL in a
`calculatedExpression`. The client must stop requesting questions, report the
error using `$log-questionnaire-errors`, and prohibit the user from completing
the form.

The Questionnaire is never completed, so this group has no rendering
confirmation and is not counted toward Must Support coverage. Instead
1. The "User Action Required" dialog asks testers to attest, true or false,
   that the DTR client notified the user of an issue with the Questionnaire and
   prevented further completion of the form. Attesting false fails that test and
   Inferno still evaluates the rest.
2. Inferno checks the `$questionnaire-package`, `$next-question` and
   `$log-questionnaire-errors` requests, and that no `$next-question` request
   followed the response containing the malformed CQL.
3. A second dialog asks testers to attest that the logged OperationOutcome
   contains no PHI.

In its "CQL Pre-population Error Handling" group, Inferno returns an adaptive
Questionnaire with one required question, Patient Last Name, whose
`initialExpression` contains malformed CQL. Because that CQL is only used for
pre-population, the client must report the error using
`$log-questionnaire-errors`, warn the user that pre-population failed, and let
the user answer the question manually and complete the form. The
Questionnaire is designed to trigger an error, so neither it nor the
QuestionnaireResponses sent with it are counted toward Must Support coverage.
1. The "User Action Required" dialog asks testers to attest, true or false,
   that the DTR client warned the user that pre-population failed for Patient
   Last Name and that the user was able to answer it manually and complete the
   form. Attesting false fails that test and Inferno still evaluates the rest.
2. Inferno checks that the Questionnaire was completed and that Patient Last
   Name has an answer whose information-origin `source` is `manual`. A missing
   information-origin extension produces a warning, not a failure.
3. Inferno checks the `$questionnaire-package`, `$next-question` and
   `$log-questionnaire-errors` requests.
4. A second dialog asks testers to attest that the logged OperationOutcome
   contains no PHI.

In both groups, if Inferno returned the item with the malformed CQL but the
client made no `$log-questionnaire-errors` request, the
`$log-questionnaire-errors` request test fails. If the client never received
that item, it is skipped. The no-PHI attestation is skipped whenever no
`$log-questionnaire-errors` request was made.

In its "No Steady State Handling" group, Inferno returns a two-stage adaptive
Questionnaire whose logic uses FHIRPath only, so no CQL Libraries are needed. The
first `$next-question` response returns three read-only calculated items. Starting
Value becomes 1 once Middle Value has a value, Middle Value is Starting Value plus 1
once Final Value has a value, and Final Value is Starting Value + Middle Value, enabled
once Starting Value is 1. A single pass gives 0 and 0, so the client must iterate to
reach the steady state of 1, 2, and 3 before continuing the form. Once a
`$next-question` request has Final Value 3, the response adds Value A and Value B, two
required, read-only items each calculated as the other plus one, so their values keep
growing and never settle. The client must treat the Questionnaire as erroneous, end
automatic population, report the error using `$log-questionnaire-errors`, and inform
the user and prohibit them from completing the form.

This Questionnaire is also never completed, so the group has no rendering
confirmation and is not counted toward Must Support coverage. Instead
1. The "User Action Required" dialog asks testers to check the calculated values of
   the first set of questions, continue the form, and then attest, true or false,
   that the DTR client stopped automatically populating the Questionnaire, notified
   the user of an issue with the Questionnaire, and prevented further completion of
   the form. Attesting false fails that test and Inferno still evaluates the rest.
2. Inferno checks the `$questionnaire-package`, `$next-question` and
   `$log-questionnaire-errors` requests, and that the client made exactly two
   `$next-question` requests: the initial request, and a second one with the steady
   state of the first set of questions, after which the client stopped. If Inferno
   returned Value A and Value B but the client made no `$log-questionnaire-errors`
   request, the `$log-questionnaire-errors` request test fails.
3. A second dialog asks testers to attest that the logged OperationOutcome
   contains no PHI.

## Tester-provided Questionnaire Tests Execution

DTR requires support for all Questionnaire features marked as must support within
DTR Questionnaire profiles. However, Inferno's fixed Questionnaires do not include
all of these features. Thus, to demonstrate them, testers must provide additional
Questionnaires with these additional elements and demonstrate their completion.
When executing group "3.1 Additional Questionnaires for Must Support Coverage",
testers have the option to provide these additional Questionnaires to respond with
in the form of `$questionnaire-response` and `$next-question` operation response
templates, which are described in detail on the [_Controlling Simulated DTR Client Responses_ page](https://github.com/inferno-framework/davinci-dtr-test-kit/wiki/Controlling-Simulated-Responses).
To demonstrate additional Questionnaires, testers will take the following steps
1. Execute group "3.1 Additional Questionnaires for Must Support Coverage", providing
   the response templates in inputs **Additional Must Support $questionnaire-package
   Response Template** and **Additional Must Support $next-question Response Template**.
2. When Inferno displays a "User Action Required" dialog asking them to request
   Questionnaires and complete them, use the client system to trigger requests
   and fill them out. Once all returned Questionnaires are completed, they
   will acknowledge that in Inferno which will continue the tests.
3. When Inferno displays a "User Action Required" dialog asking them to confirm
   that the client system rendered and populated the Questionnaires and allowed
   the tester to complete them, the tester will accurately attest to the result.
4. Inferno will complete the analysis of the interactions, including conformance
   of both client requests and Inferno simulated responses to DTR profile requirements.

## Questionnaire Feature Coverage Test Execution

Regardless of whether additional Questionnaires were completed, group "3.2 Questionnaire
Must Support" can be executed to analyze previously-sent requests and responses
for coverage of all required DTR features. Only interactions performed during the last
execution of a particular group will be considered. This means, e.g., that if you execute
group "3.1 Additional Questionnaires for Must Support Coverage" twice during a session,
only the Questionnaires completed during the second execution will be evaluated.
Requests and responses from the "Error Handling" groups are never considered,
because their Questionnaires are designed to trigger errors.

In particular, Inferno checks for support for all features marked as must support
on DTR Questionnaires, including
- Must support elements defined in the DTR Base Questionnaire profile or one of its parents,
  which can be observed on eitehr Standard or Adaptive Questionnaires.
- Must support elements defined in the DTR Standard or DTR Adaptive Questionnaire profiles,
  which must be observed on the corresponding type of Questionnaire.

Any instance of a feature observered on a Questionnaire returned to the client will be counted
because testers will have confirmed that each returned Questionnaire was completed at least
once and that the must support features within it were rendered or otherwise functioned
as required.

## Authorization Test Execution

After all other tests have been completed, run group "4 Review Authentication Interactions"
so that Inferno can review all authentication interactions performed, including at least
one example of a successful token request for which the token appeared on a subsequent DTR
request. This group requires no additional inputs from the tester either before or during
the tests.
