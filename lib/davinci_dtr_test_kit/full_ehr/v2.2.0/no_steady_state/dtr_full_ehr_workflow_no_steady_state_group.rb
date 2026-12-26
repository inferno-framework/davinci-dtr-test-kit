require_relative '../dtr_full_ehr_abstract_error_scenario_group'
require_relative 'dtr_next_question_steady_state_reached_test'
require_relative 'dtr_next_question_stopped_after_no_steady_state_test'

module DaVinciDTRTestKit
  # Scenario for ID-201: Inferno returns a two-stage adaptive Questionnaire. The first $next-question
  # response returns calculated items whose values depend on each other but settle after a few
  # iterations; once the client sends the settled values, the next response adds two required, read-only
  # items calculated from each other, so their values keep growing and never settle. The client is
  # expected to reach the steady state of the first set, then recognize that the second can't reach one,
  # stop, log the error, and stop the user. The shared error scenario setup (no rendering attestation or
  # completion check, no Must Support coverage, and the $log-questionnaire-errors group) comes from
  # DTRFullEHRV220AbstractErrorScenario.
  class DTRFullEHRV220WorkflowNoSteadyState < DTRFullEHRV220AbstractErrorScenario
    title 'No Steady State Handling'
    id :dtr_full_ehr_v220_workflow_no_steady_state
    description <<~DESCRIPTION
      During this group, the DTR client will demonstrate that it iterates on Questionnaire item enabling
      and calculation until a steady state is reached, recognizes when dependencies between items mean
      that a steady state can never be reached, reports the error to the payer using the
      `$log-questionnaire-errors` operation, and prohibits the user from completing the form.

      Inferno returns its No Steady State Questionnaire, a two-stage adaptive Questionnaire whose logic
      uses FHIRPath only, so no CQL Libraries are needed. The first `$next-question` response returns three
      calculated, read-only items. Starting Value becomes 1 once Middle Value has a value, Middle Value is
      Starting Value plus 1 once Final Value has a value, and Final Value is Starting Value + Middle Value,
      enabled once Starting Value is 1, so the client must iterate to reach the steady state of 1, 2, and 3
      ([spec-66](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-66)). Once a
      `$next-question` request has Final Value 3, the response adds Value A and Value B, two required,
      read-only items each calculated as the other plus one, so their values keep growing and never settle.
      The client is expected to treat the Questionnaire as erroneous, end automatic population, inform the
      user, and stop the user from completing the form
      ([spec-67](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-67)).

      Inferno checks that the `$questionnaire-package` and `$next-question` exchanges are conformant, that the
      client made exactly two successful `$next-question` requests (the initial request and one with the steady
      state of the first set of questions), and that the client reported the error with a conformant
      `$log-questionnaire-errors` request. The tester attests that the user was informed and stopped, and
      separately that no PHI was logged. The Questionnaire is not counted toward Must Support coverage
      because it is never completed.
    DESCRIPTION
    run_as_group

    config(
      options: {
        dtr_workflow_tag: 'no_steady_state',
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

    interaction_group, _package_group, next_question_group, log_errors_group = groups

    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_no_steady_state_interaction_wait
      title 'Retrieve the Questionnaire and stop when no steady state can be reached'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves the No Steady
        State Questionnaire, and continues the form once the client has calculated the first set of
        questions, after which the client is expected to stop the user because the calculations in the
        next `$next-question` response never reach a steady state. To continue, the tester confirms via visual
        inspection that the user was notified and prohibited from completing the form. Answering false fails
        this test, and the remaining tests are still evaluated.
      )
      flag_as_tester_initiated_exchange
      flag_as_visual_inspection
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-67'
    end

    next_question_group.test from: :dtr_full_ehr_v220_nq_steady_state_reached
    next_question_group.test from: :dtr_full_ehr_v220_nq_stopped_after_no_steady_state

    # The shared request check describes malformed CQL (spec-78), so this scenario gets its own copy.
    log_errors_group.replace :dtr_full_ehr_v220_log_errors_request_validation,
                             :dtr_full_ehr_v220_log_errors_request_validation do
      id :dtr_full_ehr_v220_no_steady_state_log_errors_request_validation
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

        If no `$log-questionnaire-errors` request was made, this test fails when Inferno returned Value A
        and Value B, because the client saw the error and did not report it. It is skipped when the client
        never received them.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@oper-1',
                            'hl7.fhir.us.davinci-dtr_2.2.0@oper-3',
                            'hl7.fhir.us.davinci-dtr_2.2.0@spec-67'

      # When no $log-questionnaire-errors request was made, the shared check talks about malformed CQL.
      # Here the client should have reported the error once Inferno returned Value A and Value B.
      def fail_or_skip_without_log_errors_request
        loop_returned = load_tagged_requests(CLIENT_NEXT_TAG, config.options[:dtr_workflow_tag]).any? do |request|
          DTRFullEHRV220NextQuestionStoppedAfterNoSteadyStateTest::NO_STEADY_STATE_LINK_IDS.any? do |link_id|
            next_question_response_returned_item?(request, link_id)
          end
        end

        assert !loop_returned,
               'Inferno returned Value A and Value B, which never reach a steady state, but the client made no ' \
               '$log-questionnaire-errors request. Clients must report the error to the payer.'

        skip 'No $log-questionnaire-errors request was made, and no $next-question response returned Value A ' \
             'and Value B, so the client had no error to report.'
      end
    end
  end
end
