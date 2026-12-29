require_relative '../dtr_full_ehr_abstract_adaptive_group'
require_relative 'coverage_information_inspect_display_test'
require_relative 'coverage_information_inspect_flag_invalid_test'
require_relative 'dtr_questionnaire_package_order_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowCoverageInformation < DTRFullEHRV220AbstractAdaptive
    title 'Coverage Information'
    id :dtr_full_ehr_v220_workflow_coverage_information
    description <<~DESCRIPTION
      During this group, the DTR client will complete Inferno's Coverage Information Questionnaire and
      demonstrate that it handles the coverage information a payer returns on a completed adaptive
      QuestionnaireResponse. The tester will visually inspect that the client:
      - associates the coverage information with the order DTR was launched for and shows it to the user
        (see [spec-46](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-46) and
        [spec-154](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-154)), and
      - lets the user flag the payer's prior authorization determination as not valid (see
        [spec-44](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-44)).

      Inferno returns a single-question adaptive Questionnaire. Inferno's simulated payer has determined
      that the prior authorization requirements for the order are satisfied, so the question asks whether
      the prior authorization number should be issued (see
      [spec-41](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-41)). When the
      question is answered, Inferno marks the QuestionnaireResponse `completed` and adds a
      [coverage-information](https://hl7.org/fhir/us/davinci-crd/2.2.1/StructureDefinition-ext-coverage-information.html)
      extension saying that the order is covered. If the answer is Yes, the extension also says that prior
      authorization is satisfied and includes the prior authorization number in `satisfied-pa-id`.

      Inferno returns the Questionnaire only when DTR is launched for an order, which the client sends in
      the must support `order` parameter of `$questionnaire-package`. Inferno links that order to the
      QuestionnaireResponse in its
      [context](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-dtr-questionnaireresponse-definitions.html#QuestionnaireResponse.extension:context)
      extension, so that the client can associate the returned coverage information with it. Once the
      form is complete, the tester continues and follows the steps in each visual inspection test, which
      are skipped if Inferno did not return the coverage information they inspect.

      Whether the client replaces or adds to coverage information already on the order (see
      [spec-47](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-47)) is not
      tested by this group.
    DESCRIPTION
    run_as_group

    config(
      options: {
        dtr_workflow_tag: 'coverage_information',
        qp_response_template_fixture: File.join('coverage_information',
                                                'parameters_questionnaire_coverage_information.json'),
        nq_questionnaire_template_fixture: File.join('coverage_information',
                                                     'coverage_information_next_question_template.json'),
        interaction_message: <<~MESSAGE
          Inferno will wait while the tester uses the DTR client to complete Inferno's Coverage Information
          Questionnaire, retrieved from Inferno's simulated payer server:
          - Launch DTR for an order, so that the client sends a DeviceRequest, MedicationRequest,
            NutritionOrder, ServiceRequest, Encounter, or Appointment with an id in the `order` parameter of
            `$questionnaire-package`. Inferno returns the Questionnaire only for such requests.
          - Answer **Yes** to the question asking whether the prior authorization number should be issued,
            and continue the form until it is complete. The completed QuestionnaireResponse includes the
            payer's coverage information.

          Keep the DTR client open: the following tests ask you to save the response and inspect how the
          DTR client shows the coverage information.

          Once the form is complete, [click here](%<continuation_url>s) to continue.
        MESSAGE
      }
    )

    interaction_group, package_group, = groups

    # The visual inspection tests below cover how the client handles the coverage information Inferno
    # returns, so the general rendering attestation isn't needed.
    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction
    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_coverage_information_interaction_wait
      title 'Retrieve and complete the Coverage Information Questionnaire'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR for an order, and the client
        retrieves and completes Inferno's Coverage Information Questionnaire. The tester continues once the
        form is complete, and the group goes on to the visual inspection tests.
      )
      flag_as_tester_initiated_exchange
    end

    # The inspections wait for the tester, so they come before the completion check: no wait is allowed
    # between it and the $next-question validation tests (see DTRFullEHRV220AbstractAdaptive).
    interaction_group.test from: :dtr_full_ehr_v220_coverage_information_inspect_display
    interaction_group.test from: :dtr_full_ehr_v220_coverage_information_inspect_flag_invalid
    interaction_group.reorder :dtr_full_ehr_v220_coverage_information_inspect_display, 1
    interaction_group.reorder :dtr_full_ehr_v220_coverage_information_inspect_flag_invalid, 2

    package_group.test from: :dtr_full_ehr_v220_coverage_information_qp_order
  end
end
