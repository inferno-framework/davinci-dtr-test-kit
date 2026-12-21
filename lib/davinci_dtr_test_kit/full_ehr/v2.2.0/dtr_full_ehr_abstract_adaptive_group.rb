require_relative 'interaction/interaction_wait_test'
require_relative 'interaction/adaptive_questionnaires_completed_test'
require_relative 'interaction/ui_display_and_interaction_attestation_test'
require_relative 'request/dtr_questionnaire_package_request_validation_test'
require_relative 'response/dtr_questionnaire_package_response_validation_test'
require_relative 'request/dtr_next_question_request_validation_test'
require_relative 'response/dtr_next_question_response_validation_test'

module DaVinciDTRTestKit
  # Abstract test group to use for scenarios that require adaptive Questionnaires
  # Sets up the interaction and peforms all the validation to confirm that
  # all unique Questionnaires returned by Inferno have been displayed correctly,
  # completed at least once, and stored into the EHR.
  #
  # When extending, set the following config options to control the interaction
  # and verification performed
  # - dtr_workflow_tag: (Required) provide a tag for use in distinguishing requests made
  #   during this interaction test. Used to scope the verifications performed
  #   to just those received during this group's interaction.
  # - dtr_sub_workflow_tag: (Optional) set on an individual interaction wait test to add a tag to
  #   the requests received during that wait, so that later tests can tell apart the sets of
  #   requests made within the scenario, such as when the group has more than one wait test.
  # - qp_single_use: (Optional) set to true if Inferno should return only one successful
  #   response to the $questionnaire-package operation during the interaction.
  #   If set, subsequent calls to the operation will return an OperationOutcome.
  # - interaction_message / interaction_attestation: (Optional, set at most one) customize the start
  #   of the interaction wait message (everything before the endpoint details). interaction_message
  #   is markdown with `%<continuation_url>s` where the link to continue belongs. interaction_attestation
  #   is a Hash of `instructions` and a `statement` completing "I attest that ...", which Inferno lays
  #   out in the standard true / false attestation format. If neither is set, the standard message is
  #   used. See DTRFullEHRV220InteractionWaitTest#interaction_message.
  # - skip_if_attested_false: (Optional) set on an interaction wait test that continues an earlier
  #   wait in the same group, to the id of that earlier wait. The test skips instead of waiting
  #   unless the earlier wait passed: when the tester attested false to it or stopped waiting in it
  #   (both fail it), or it was skipped.
  # - skip_unless_questionnaire_returned: (Optional) set on an interaction wait test that needs a
  #   Questionnaire Inferno returned during an earlier wait in the same group, to a Hash with `wait`,
  #   the id of that earlier wait, and `expired`, true if the Questionnaire must have been returned
  #   expired (Questionnaire.effectivePeriod.end). The test skips instead of waiting unless a
  #   $questionnaire-package request made during that wait got one. The earlier wait must set a
  #   dtr_sub_workflow_tag.
  # - hide_endpoint_details: (Optional) set on an interaction wait test during which no requests are
  #   expected, to leave the endpoints and authentication details out of its message.
  # - qp_continue_on_request: (Optional) set on an interaction wait test to continue it as soon as
  #   Inferno returns a Questionnaire package. The interaction_message can offer a link to stop
  #   waiting with `%<stop_waiting_url>s`, which fails the test with a message saying so.
  # - qp_expire_questionnaires: (Optional) set to true on an interaction wait test to expire every
  #   Questionnaire Inferno returns during it as of the time the wait started
  #   (Questionnaire.effectivePeriod.end). A $questionnaire-package request with a `changedsince`
  #   at or before that time (or one that isn't an instant) gets the expired Questionnaires rather
  #   than the "nothing has changed" response. Set it to :keep on a later wait in the same group to
  #   keep the Questionnaires expired as of the same time.
  # - qp_response_template_*: (Required) one of the following must be set to specified
  #   to indicate the source of the template that Inferno will use to build for responses
  #   to $questionnaire-package operation requests. Templates come in the form of a FHIR
  #   Parameters resource in json format. See https://github.com/inferno-framework/davinci-dtr-test-kit/wiki/Controlling-Simulated-Responses
  #   on the wiki for more details on the format for these templates and how Inferno
  #   turns them into actual responses. Adaptive Questionnaires in the template can be
  #   placeholders built from the nq_questionnaire_template_* template (see
  #   PackageQuestionnaireTemplates).
  #   - qp_response_template_fixture: path relative to the `lib/davinci_dtr_test_kit/full_ehr/fixtures`
  #     directory pointing to a file containing the template. Used when the scenario
  #     uses developer-specified responses.
  #   - qp_response_template_input: the name of an input that will contain template.
  #     Used when testers can provide their own Questionnaires.
  # - nq_questionnaire_template_*: (Required) one of the following must be set to specified
  #   to indicate the source of the template that Inferno will use to build for responses
  #   to $next-question operation requests. Tmplates come in the form of either a single or
  #   a json array of FHIR Questionnaire resources in json format. See https://github.com/inferno-framework/davinci-dtr-test-kit/wiki/Controlling-Simulated-Responses
  #   on the wiki for more details on the format for these templates and how Inferno
  #   turns them into actual responses.
  #   - nq_questionnaire_template_fixture: path relative to the `lib/davinci_dtr_test_kit/full_ehr/fixtures`
  #     directory pointing  to a file containing the template. Used when the scenario
  #     uses developer-specified responses.
  #   - nq_questionnaire_template_input: the name of an input that will contain template.
  #     Used when testers can provide their own Questionnaires.
  # - library_bundle_*: (Optional) If there are CQL Libraries that need to be included in
  #   Inferno responses that are not already specified directly in the other templates,
  #   one of the following must be set to indicate the source of a Bundle that includes those
  #   Libraries. If none is specified, no Libraries will be added. Inferno adds a Library when
  #   its `url` (and `version`, if the reference has one) matches a reference from a returned
  #   Questionnaire or item (see FullEHRV220SupportingResources for which references count).
  #   - library_bundle_fixture: path relative to the `lib/davinci_dtr_test_kit/full_ehr/fixtures`
  #     directory pointing to a file containing the libraries Bundle. Used when the scenario
  #     uses developer-specified responses.
  #   - library_bundle_input: the name of an input that will contain the libraries Bundle.
  #     Used when testers can provide their own Questionnaires.
  # - value_set_bundle_*: (Optional) If there are ValueSet resources that need to be included in
  #   Inferno responses that are not already specified directly in the other templates,
  #   one of the following must be set to indicate the source of a Bundle that includes those
  #   ValueSets. If none is specified, no ValueSets will be added. Inferno selects ValueSets
  #   to include the same way as Libraries.
  #   - value_set_bundle_fixture: path relative to the `lib/davinci_dtr_test_kit/full_ehr/fixtures`
  #     directory pointing to a file containing the ValueSet Bundle. Used when the scenario
  #     uses developer-specified responses.
  #   - value_set_bundle_input: the name of an input that will contain the ValueSet Bundle.
  #     Used when testers can provide their own Questionnaires.
  # - short_circuit_pass_input: (Optional) If testers can decide to not complete any Questionnaires
  #   during this group (e.g., for the must support group when no additional elements need to
  #   be demonstrated), points to an input that indicates that decision. When Questionnaires
  #   are not completed in this way, all tests in this group pass vacuously.
  #   The input must be a radio type that returns a value of 'true' when the tests should
  #   be run.
  # - short_circuit_pass_message: (Optional) Message to use as the vacuous pass message
  #   when tester decides not to run the tests. If not provided a default is used.
  # - adaptive_questionnaires_optional: (Optional) Set to true if it is ok for there not
  #   to be any adaptive questionnaires and therefore no observed $next-question
  #   calls to be validated
  class DTRFullEHRV220AbstractAdaptive < Inferno::TestGroup
    title 'Adaptive or Standard Questionnaire (Abstract)'
    id :dtr_full_ehr_v220_abstract_adaptive
    description <<~DESCRIPTION
      Abstract group testing adaptive qustionnaires, and optionally standard ones as well
    DESCRIPTION
    run_as_group

    group do
      title 'Interaction'
      test from: :dtr_full_ehr_v220_interaction_wait
      test from: :dtr_full_ehr_v220_ui_display_and_interaction
      # no wait tests are allowed between this test and the $next-question
      # validation tests to allow passing of $questionnaire-package response
      # analysis to flow to those tests. If wait tests need to be added,
      # switch to output/input passing to accomplish this.
      test from: :dtr_full_ehr_v220_adaptive_questionnaires_completed
    end

    group do
      title '$questionnaire-package'
      test from: :dtr_full_ehr_v220_qp_request_validation
      test from: :dtr_full_ehr_v220_qp_response_validation
    end

    group do
      title '$next-question'
      test from: :dtr_full_ehr_v220_nq_request_validation
      test from: :dtr_full_ehr_v220_nq_response_validation
    end
  end
end
