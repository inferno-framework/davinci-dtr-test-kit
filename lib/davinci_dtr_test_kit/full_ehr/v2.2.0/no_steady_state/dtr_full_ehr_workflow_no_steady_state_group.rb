require_relative '../dtr_full_ehr_abstract_adaptive_group'
require_relative 'dtr_next_question_steady_state_reached_test'
require_relative '../request/dtr_log_questionnaire_errors_request_validation_test'

module DaVinciDTRTestKit
  # Scenario for ID-201: Inferno returns a two-stage adaptive Questionnaire. The first $next-question
  # response returns calculated items whose enabling and values depend on each other but settle after a
  # few iterations; the second adds two required, read-only items calculated from each other, so their
  # values keep growing and never settle. The client is expected to reach the steady state of the first
  # set, then recognize that the second can't reach one, log the error, and stop the user. The form is
  # never completed, so the standard adaptive group is used without its rendering attestation and
  # completion check, and the group is excluded from Must Support coverage.
  class DTRFullEHRV220WorkflowNoSteadyState < DTRFullEHRV220AbstractAdaptive
    title 'No Steady State Handling'
    id :dtr_full_ehr_v220_workflow_no_steady_state
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that it iterates on Questionnaire item enabling
      and calculation until a steady state is reached, recognizes when dependencies between items mean
      that a steady state can never be reached, reports the error to the payer using the
      `$log-questionnaire-errors` operation, and prohibits the user from completing the form.

      Inferno returns its No Steady State Questionnaire, a two-stage adaptive Questionnaire whose logic
      uses FHIRPath only, so no CQL Libraries are needed. The first `$next-question` response returns three
      calculated, read-only items: Final Value, Middle Value, and Starting Value. Each is calculated from the
      item listed after it and enabled only once that item has a value, so the client must iterate to reach
      the steady state of 1, 2, and 3
      ([spec-66](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-66)). Once
      these are sent, the next `$next-question` response adds Value A and Value B, two required, read-only
      items each calculated as the other plus one, so their values keep growing and never settle. The client
      is expected to treat the Questionnaire as erroneous, end automatic population, inform the user, and
      stop the user from completing the form
      ([spec-67](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-67)).

      Inferno checks that the `$questionnaire-package` and `$next-question` exchanges are conformant, that a
      `$next-question` request included the steady state of the first set of questions, and that the client
      reported the error with a conformant `$log-questionnaire-errors` request. The tester attests that the
      user was informed and stopped. The Questionnaire is not counted toward Must Support coverage because it
      is never completed.
    DESCRIPTION
    run_as_group

    config(
      options: {
        qp_single_use: true,
        dtr_workflow_tag: 'no_steady_state',
        dtr_exclude_from_questionnaire_must_support: true,
        qp_response_template_fixture: File.join('no_steady_state', 'parameters_questionnaire_no_steady_state.json'),
        nq_questionnaire_template_fixture: File.join('no_steady_state', 'no_steady_state_next_question_template.json'),
        interaction_attestation: {
          instructions: <<~INSTRUCTIONS,
            Inferno will wait while the tester uses the DTR client to begin completion of Inferno's No Steady
            State Questionnaire. The Questionnaire is not expected to be completed but testers must:
            - Launch DTR, check that the client calculates the first set of questions as Starting Value 1,
              Middle Value 2, and Final Value 3, and continue the form.
            - Be prevented from completing the form by the DTR client which will warn them that the
              calculations in the second set of questions (Value A and Value B) never reach a steady state.
          INSTRUCTIONS
          statement: 'the DTR client stopped automatically populating the Questionnaire, notified the user of ' \
                     'an issue with the Questionnaire, and prevented further completion of the form.'
        }
      }
    )

    interaction_group, _package_group, next_question_group = groups

    # The form is never completed, so the rendering attestation and the completion check of the
    # standard adaptive group don't apply.
    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction
    interaction_group.remove :dtr_full_ehr_v220_adaptive_questionnaires_completed
    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_no_steady_state_interaction_wait
      title 'Retrieve the Questionnaire and stop when no steady state can be reached'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves the No Steady
        State Questionnaire, and continues the form once the client has calculated the first set of
        questions, after which the client is expected to stop the user because the calculations in the
        next `$next-question` response never reach a steady state. To continue, the tester attests whether
        the user was notified and prohibited from completing the form. Attesting false fails this test, and
        the remaining tests are still evaluated.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-67'
    end

    next_question_group.test from: :dtr_full_ehr_v220_nq_steady_state_reached

    group do
      title '$log-questionnaire-errors'

      test from: :dtr_full_ehr_v220_log_errors_request_validation do
        description %(
          The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-67)
          that, when dependencies mean a steady state cannot be reached, the client treat the Questionnaire
          as erroneous. DTR clients report Questionnaire errors to the payer using the
          [`$log-questionnaire-errors`](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html)
          operation, which DTR applications
          [SHALL support](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html#ci-c-oper-1).

          During this test, Inferno verifies that each `$log-questionnaire-errors` request was sent to
          Inferno's `$log-questionnaire-errors` endpoint with a Parameters resource that conforms to the
          [DTR Log Questionnaire Errors Input Parameters](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-dtr-log-errors-input-parameters.html)
          profile, which requires a `questionnaire` canonical and an `operationOutcome` resource, and
          that the canonical identifies the Questionnaire Inferno returned during the interaction. The
          canonical
          [SHOULD be version-specific](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html#ci-c-oper-3),
          so a canonical without a version produces a warning rather than a failure.
        )
        verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@oper-1',
                              'hl7.fhir.us.davinci-dtr_2.2.0@oper-3',
                              'hl7.fhir.us.davinci-dtr_2.2.0@spec-67'
      end
    end
  end
end
