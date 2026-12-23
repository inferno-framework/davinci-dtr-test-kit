require_relative 'dtr_full_ehr_abstract_adaptive_group'
require_relative 'interaction/log_questionnaire_errors_no_phi_attestation_test'
require_relative 'request/dtr_log_questionnaire_errors_request_validation_test'

module DaVinciDTRTestKit
  # Abstract test group for error scenarios: Inferno returns an adaptive Questionnaire built to trigger
  # an error that the DTR client must detect and report to the payer using $log-questionnaire-errors.
  # What the client should do next depends on the error, such as stopping the user or letting the user
  # answer manually, so each scenario adds its own checks for that.
  #
  # Builds on DTRFullEHRV220AbstractAdaptive, so see that group for the config options. Because the
  # Questionnaire is built to trigger an error, this group
  # - removes the rendering attestation and the completion check from the interaction group,
  # - has Inferno return only one successful $questionnaire-package response (qp_single_use), and
  # - leaves the Questionnaire out of Questionnaire Must Support coverage.
  # It also adds a $log-questionnaire-errors group that checks the logged request and asks the tester
  # to attest that it contains no PHI.
  #
  # When extending, set dtr_workflow_tag, the response template fixtures and the
  # interaction_attestation, and replace the interaction wait test
  # (:dtr_full_ehr_v220_interaction_wait) to give it the scenario's id, title, description and
  # requirements. Tests that are specific to the error go in the $next-question group.
  class DTRFullEHRV220AbstractErrorScenario < DTRFullEHRV220AbstractAdaptive
    title 'Error Scenario (Abstract)'
    id :dtr_full_ehr_v220_abstract_error_scenario
    description <<~DESCRIPTION
      Abstract group for scenarios in which the DTR client must detect an error in an adaptive
      Questionnaire and report it using `$log-questionnaire-errors`.
    DESCRIPTION
    run_as_group

    config(
      options: {
        qp_single_use: true,
        dtr_exclude_from_questionnaire_must_support: true
      }
    )

    interaction_group = groups.first

    # The rendering attestation and the completion check of the standard adaptive group don't fit a
    # Questionnaire built to trigger an error. Each scenario adds its own checks instead.
    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction
    interaction_group.remove :dtr_full_ehr_v220_adaptive_questionnaires_completed

    group do
      title '$log-questionnaire-errors'

      test from: :dtr_full_ehr_v220_log_errors_request_validation
      test from: :dtr_full_ehr_v220_log_errors_no_phi_attestation
    end
  end
end
