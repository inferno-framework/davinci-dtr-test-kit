require 'erb'
require 'time'
require_relative '../../descriptions'
require_relative '../../../urls'
require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'
require_relative '../next_question_template_questionnaires'
require_relative '../package_questionnaire_templates'
require_relative '../../fixture_loader'
require_relative '../../short_circuit_interaction_verification'

module DaVinciDTRTestKit
  class DTRFullEHRV220InteractionWaitTest < Inferno::Test
    include URLs
    include NextQuestionTemplateQuestionnaires
    include PackageQuestionnaireTemplates
    include ShortCircuitInteractionVerification
    include QuestionnaireHelper

    id :dtr_full_ehr_v220_interaction_wait
    title 'Retrieve and complete Questionnaire(s)'
    description %(
      Inferno will act as a Payer DTR Server while the tester launches DTR and completes the questionnaire.
    )

    input :client_id,
          title: 'Client Id',
          type: 'text',
          optional: false,
          locked: true,
          description: INPUT_CLIENT_ID_LOCKED
    # input :questionaire_package_response_template,
    #       title: '$questionnaire-package Response Template',
    #       type: 'textarea',
    #       optional: true,
    #       description: %(
    #         Template used to generate responses to invocations of the $questionnaire-package
    #         operation. This will be a single Parameters resource in json form. Inferno will
    #         select the `parameter` entries within it to return based on selection criteria
    #         within the template evaluated against the request details.
    #       ),
    #       default: '{ "ResourceType": "Parameters" }'
    # input :next_question_response_template,
    #       title: '$next-question Response Template',
    #       type: 'textarea',
    #       optional: true,
    #       description: %(
    #         Template used to generate responses to invocations of the $questionnaire-package
    #         operation. This will be a list of Questionnaire resources in json form. Inferno
    #         will select which Questionnaire to use based on the Questionnaire url indicated
    #         in the request and will select the `item` entries to add based on selection criteria
    #         within the template evaluated against the request details.
    #       ),
    #       default: '[]'
    # input :value_set_expansions,
    #       title: 'ValueSet $expand Data',
    #       type: 'textarea',
    #       optional: true,
    #       description: %(
    #         Template used to generate responses to invocations of the ValueSet/$expand
    #         operation. This will be a list of ValueSet resources in json form. Inferno
    #         will select the entry to use by matching the `url` parameter against the
    #         ValueSet `url` element.
    #       ),
    #       default: '[]'
    output :continuation_url, :attest_true_url, :attest_false_url, :stop_waiting_url, :questionnaire_expiry_time

    STOP_WAITING_MESSAGE = 'The tester stopped waiting because the DTR client did not make the expected request.'.freeze

    DEFAULT_INTERACTION_MESSAGE = <<~MESSAGE.freeze
      Inferno will wait while the tester uses the DTR client to complete
      one or more DTR Questionnaires retrieved from Inferno's simulated
      payer server.

      When all Questionnaires returned by Inferno during this period
      have been completed and saved to the EHR [Click here](%<continuation_url>s)
      to continue.
    MESSAGE

    run do
      skip_if_earlier_wait_attested_false
      skip_unless_questionnaire_returned
      clear_short_circuit_flag
      unless run_tests?
        short_circuit_validation_tests(:pass)
        short_circuit_pass(message: config.options[:short_circuit_pass_message])
      end

      validate_response_template_inputs

      output(**dialog_urls)
      record_questionnaire_expiry_time

      wait(
        identifier: client_id,
        timeout: 1200,
        message: [interaction_message, endpoint_details].compact.join("\n")
      )
    end

    # other things that might go into the wait message
    # - Whether multiple successful $questionnaire-package requests are allowed (options)
    # - whether the Questionnaires are provided by Inferno or the tester (options)

    private

    # The wait message supports two patterns, chosen by config option:
    # - Continuation (`interaction_message`, or the default): whatever the tester did, they continue
    #   with a single link, written into the message as `%<continuation_url>s`. The test passes.
    # - Attestation (`interaction_attestation`): the tester followed specific instructions and should
    #   have seen specific reactions. The option is a Hash with `instructions` (markdown telling the
    #   tester what to do) and `statement` (what they attest to, completing "I attest that ...").
    #   Inferno lays these out in the standard attestation format agreed for all DTR client
    #   scenarios, followed by true / false links. Attesting false fails the test, and the group
    #   still evaluates the requests made during the interaction.
    # Both patterns use the links from interaction_urls. Only the links shown in the dialog are output.
    def interaction_message
      if attestation?
        if config.options[:interaction_message].present?
          raise Inferno::Exceptions::TestSuiteImplementationException.new(
            'interaction wait message', 'set interaction_message or interaction_attestation, not both'
          )
        end

        return attestation_message(**config.options[:interaction_attestation])
      end

      format(config.options[:interaction_message] || DEFAULT_INTERACTION_MESSAGE, **interaction_urls)
    end

    def attestation_message(instructions:, statement:)
      <<~MESSAGE
        #{instructions.strip}

        Once the above steps have been completed, respond to the following statement
        to continue to Inferno's evaluation of the interaction:

        I attest that #{statement.strip}

        [Click here](#{interaction_urls[:attest_true_url]}) if the above statement is **true**.

        [Click here](#{interaction_urls[:attest_false_url]}) if the above statement is **false**.
      MESSAGE
    end

    def attestation?
      config.options[:interaction_attestation].present?
    end

    # The links the dialog shows: both attestation links, or those the interaction message names.
    def dialog_urls
      return interaction_urls.slice(:attest_true_url, :attest_false_url) if attestation?

      message = config.options[:interaction_message] || DEFAULT_INTERACTION_MESSAGE
      interaction_urls.select { |key, _url| message.include?("%<#{key}>s") }
    end

    # A wait with hide_endpoint_details expects no requests (e.g., it only asks the tester to confirm
    # something), so the dialog leaves out the endpoints and how to authenticate.
    def endpoint_details
      return if config.options[:hide_endpoint_details]

      <<~MESSAGE
        ### Endpoints

        Available endpoints on Inferno's simulated payer server include

        - FHIR Base: `#{fhir_base_url}`
        - Questionnaire Package Operation: `#{questionnaire_package_url}`
        - Next Question Operation: `#{next_url}`
        - ValueSet Expand Operation: `#{value_set_expand_url}`
        - Log Questionnaire Errors Operation: `#{log_questionnaire_errors_url}`

        ### Authentication and Identification

        Requests must be authenticated by first obtaining an access token
        for client `#{client_id}` from Inferno's token endpoint: `#{token_url}`.
        Only requests including an obtained access token as a bearer token
        in the `Authorization` header of the HTTP request will be recognized
        as associated with this session and return successful responses.
      MESSAGE
    end

    # With qp_expire_questionnaires: true, every Questionnaire Inferno returns during this wait expired
    # when the wait started (see FullEHRV220QuestionnairePackageEndpoint#questionnaire_expiry_time). A
    # later wait with qp_expire_questionnaires: :keep keeps that time, so it doesn't record a new one.
    def record_questionnaire_expiry_time
      return unless config.options[:qp_expire_questionnaires] == true

      output(questionnaire_expiry_time: Time.now.utc.iso8601(3))
    end

    # The wait is identified by the client id, so every link resumes it with that token: true and
    # continue pass the test, false and stop waiting fail it. Stop waiting, for a wait that continues
    # on a request, explains the failure.
    def interaction_urls
      @interaction_urls ||= {
        continuation_url: "#{resume_pass_url}?token=#{client_id}",
        attest_true_url: "#{resume_pass_url}?token=#{client_id}",
        attest_false_url: "#{resume_fail_url}?token=#{client_id}",
        stop_waiting_url: "#{resume_fail_url}?token=#{client_id}&message=#{ERB::Util.url_encode(STOP_WAITING_MESSAGE)}"
      }
    end

    # A wait that continues an interaction started by an earlier wait in the same group (option
    # `skip_if_attested_false`, the id of that earlier wait) has nothing to continue when the
    # tester attested false to the earlier one, or the earlier one was skipped, so it skips
    # instead of waiting.
    def skip_if_earlier_wait_attested_false
      earlier_wait_id = config.options[:skip_if_attested_false]
      return if earlier_wait_id.blank?

      earlier_wait = earlier_wait_test(earlier_wait_id.to_s)
      earlier_result = Inferno::Repositories::Results.new.current_result_for_test_session(test_session_id,
                                                                                          test_id: earlier_wait.id)
      skip_if earlier_result&.result == 'fail', earlier_wait_failed_message(earlier_wait)
      # In a chain of waits, a skipped earlier wait means the one before it was not completed.
      skip_if earlier_result&.result == 'skip',
              "Skipped because the previous step, '#{earlier_wait.title}', was skipped."
    end

    # A wait that relies on Inferno having returned a Questionnaire during an earlier wait in the same
    # group (option `skip_unless_questionnaire_returned`, a Hash with `wait`, the id of that earlier
    # wait, and `expired`, true if the Questionnaire must have been returned expired) skips when no
    # $questionnaire-package request made during that wait got one. The earlier wait must set a
    # dtr_sub_workflow_tag, so that its requests can be told apart.
    def skip_unless_questionnaire_returned
      required = config.options[:skip_unless_questionnaire_returned]
      return if required.blank?

      earlier_wait = earlier_wait_test(required[:wait].to_s)
      expired = required[:expired] == true
      returned = questionnaires_returned_during(earlier_wait).any? do |questionnaire|
        questionnaire.effectivePeriod&.end.present? == expired
      end
      skip_if !returned,
              "Skipped because no $questionnaire-package request made during '#{earlier_wait.title}' got " \
              "#{expired ? 'an expired Questionnaire' : 'a Questionnaire that had not expired'} from Inferno."
    end

    def questionnaires_returned_during(earlier_wait)
      sub_workflow_tag = earlier_wait.config.options[:dtr_sub_workflow_tag]
      if sub_workflow_tag.blank?
        raise Inferno::Exceptions::TestSuiteImplementationException.new(
          'skip_unless_questionnaire_returned option',
          "the wait '#{earlier_wait.id}' sets no dtr_sub_workflow_tag to find its requests by"
        )
      end

      # Read without load_tagged_requests, which would list the earlier wait's requests under this one.
      tags = [QUESTIONNAIRE_PACKAGE_TAG, config.options[:dtr_workflow_tag], sub_workflow_tag].compact
      earlier_requests = Inferno::Repositories::Requests.new.tagged_requests(test_session_id, tags)
      parsed_operation_bodies(earlier_requests)
        .select { |_request, parameters| parameters.is_a?(FHIR::Parameters) }
        .flat_map { |_request, parameters| questionnaires_from_questionnaire_package_output_parameters(parameters) }
    end

    def earlier_wait_failed_message(earlier_wait)
      if earlier_wait.config.options[:interaction_attestation].present?
        "Skipped because the tester attested that the previous step, '#{earlier_wait.title}', " \
          'was not completed as described.'
      else
        "Skipped because the tester stopped waiting in the previous step, '#{earlier_wait.title}'."
      end
    end

    def earlier_wait_test(earlier_wait_id)
      siblings = self.class.parent&.children || []
      matches = siblings.select do |child|
        child.id.to_s == earlier_wait_id || child.id.to_s.end_with?("-#{earlier_wait_id}")
      end
      return matches.first if matches.one?

      raise Inferno::Exceptions::TestSuiteImplementationException.new(
        'skip_if_attested_false option',
        "expected one test in the same group with id '#{earlier_wait_id}', found #{matches.length}"
      )
    end

    def run_tests?
      input_name = config.options[:short_circuit_pass_input]
      return true if input_name.blank?

      send(input_name) == 'true'
    end

    def validate_response_template_inputs
      validate_qp_response_template_input
      validate_nq_questionnaire_template_input
      validate_package_template_placeholders
      validate_supporting_resource_bundle_input(config.options[:library_bundle_input])
      validate_supporting_resource_bundle_input(config.options[:value_set_bundle_input])
    rescue Inferno::Exceptions::AssertionException => e
      short_circuit_validation_tests(:skip)
      raise e
    end

    def validate_qp_response_template_input
      input_name = config.options[:qp_response_template_input]
      return if input_name.blank?

      title = input_title(input_name)
      value = send(input_name)
      assert value.present?, "No response template provided by the user in input '#{title}'."

      parsed = parse_qp_template_value(value, title)
      assert parsed.is_a?(FHIR::Parameters),
             "Input '#{title}' must contain a Parameters resource for the $questionnaire-package " \
             'response template.'
    end

    def parse_qp_template_value(value, title)
      FHIR.from_contents(value)
    rescue StandardError
      assert false, "Input '#{title}' does not contain valid JSON."
    end

    # Unlike the endpoint's own parsing (which silently discards array entries that aren't
    # Questionnaires, since the tester may legitimately be mid-workflow when a request comes in),
    # this pre-wait check fails on the first bad entry: there's no reason to let the tester start
    # the interaction with a template that's already known to be broken.
    def validate_nq_questionnaire_template_input
      input_name = config.options[:nq_questionnaire_template_input]
      return if input_name.blank?

      title = input_title(input_name)
      value = send(input_name)
      assert value.present?, "No response template provided by the user in input '#{title}'."

      parsed_json = JSON.parse(value)
      is_array = parsed_json.is_a?(Array)
      questionnaire_jsons = is_array ? parsed_json : [parsed_json]

      questionnaire_jsons.each_with_index do |questionnaire_json, index|
        next if parse_template_questionnaire(questionnaire_json).present?

        location = is_array ? "at index #{index} of input '#{title}'" : "in input '#{title}'"
        assert false, "Invalid $next-question response template: expected a Questionnaire #{location}."
      end
    rescue JSON::ParserError
      assert false, "Input '#{title}' does not contain valid JSON."
    end

    # Each placeholder Questionnaire in a tester's $questionnaire-package template must name a
    # $next-question template Questionnaire, or Inferno would have nothing to build it from.
    def validate_package_template_placeholders
      input_name = config.options[:qp_response_template_input]
      return if input_name.blank?

      title = input_title(input_name)
      template_placeholder_canonicals(FHIR.from_contents(send(input_name))).each do |canonical|
        assert find_next_question_template(canonical).present?,
               "Input '#{title}' builds a Questionnaire from the $next-question template #{canonical}, " \
               'but no $next-question template Questionnaire has that url.'
      end
    end

    def next_question_templates
      @next_question_templates ||=
        if config.options[:nq_questionnaire_template_fixture].present?
          [FixtureLoader.instance[config.options[:nq_questionnaire_template_fixture]]].grep(FHIR::Questionnaire)
        elsif config.options[:nq_questionnaire_template_input].present?
          questionnaires_from_template_value(send(config.options[:nq_questionnaire_template_input]))
        else
          []
        end
    end

    # Library and ValueSet Bundle inputs are optional, so an empty value is allowed.
    def validate_supporting_resource_bundle_input(input_name)
      return if input_name.blank?

      value = send(input_name)
      return if value.blank?

      title = input_title(input_name)
      parsed = parse_qp_template_value(value, title)
      assert parsed.is_a?(FHIR::Bundle), "Input '#{title}' must contain a Bundle resource."
    end

    # config.options input references are stored as input names (e.g. 'additional_ms_qp_responses');
    # testers only ever see the input's title in the UI, so error messages should use that instead.
    def input_title(input_name)
      config.input(input_name.to_sym)&.title || input_name
    end
  end
end
