require_relative '../../descriptions'
require_relative '../../../urls'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'
require_relative '../next_question_template_questionnaires'
require_relative '../package_questionnaire_templates'
require_relative '../../fixture_loader'
require_relative '../../short_circuit_interaction_verification'

module DaVinciDTRTestKit
  class DTRFullEHRV220InteractionWaitTest < Inferno::Test
    include URLs
    include QuestionnaireHelper
    include NextQuestionTemplateQuestionnaires
    include PackageQuestionnaireTemplates
    include ShortCircuitInteractionVerification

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
    output :continuation_url, :attest_true_url, :attest_false_url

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
      clear_short_circuit_flag
      unless run_tests?
        short_circuit_validation_tests(:pass)
        short_circuit_pass(message: config.options[:short_circuit_pass_message])
      end

      validate_response_template_inputs

      output(**dialog_urls)

      wait(
        identifier: client_id,
        timeout: 1200,
        message: <<~MESSAGE
          #{interaction_message}

          ### Endpoints

          Available endpoints on Inferno's simulated payer server include

          - FHIR Base: `#{fhir_base_url}`
          - Questionnaire Package Operation: `#{questionnaire_package_url}`
          - Next Question Operation: `#{next_url}`
          - ValueSet Expand Operation: `#{value_set_expand_url}`
          - Log Questionnaire Errors Operation: `#{log_questionnaire_errors_url}`

          ### Authenticated and Identification

          Requests must be authenticated by first obtaining an access token
          for client `#{client_id}` from Inferno's token endpoint: `#{token_url}`.
          Only requests including an obtained access token as a bearer token
          in the `Authentication` header of the HTTP request will be recognized
          as associated with this session and return successful responses.
        MESSAGE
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

    def dialog_urls
      keys = attestation? ? %i[attest_true_url attest_false_url] : %i[continuation_url]
      interaction_urls.slice(*keys)
    end

    # The wait is identified by the client id, so every link resumes it with that token: true and
    # continue pass the test, false fails it.
    def interaction_urls
      @interaction_urls ||= {
        continuation_url: "#{resume_pass_url}?token=#{client_id}",
        attest_true_url: "#{resume_pass_url}?token=#{client_id}",
        attest_false_url: "#{resume_fail_url}?token=#{client_id}"
      }
    end

    # A wait that continues an interaction started by an earlier wait in the same group (option
    # `skip_if_attested_false`, the id of that earlier wait) has nothing to continue when the
    # tester attested false to the earlier one, so it skips instead of waiting.
    def skip_if_earlier_wait_attested_false
      earlier_wait_id = config.options[:skip_if_attested_false]
      return if earlier_wait_id.blank?

      earlier_wait = earlier_wait_test(earlier_wait_id.to_s)
      earlier_result = Inferno::Repositories::Results.new.current_result_for_test_session(test_session_id,
                                                                                          test_id: earlier_wait.id)
      skip_if earlier_result&.result == 'fail',
              "Skipped because the tester attested that the previous step, '#{earlier_wait.title}', " \
              'was not completed as described.'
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
      validate_package_questionnaires_unique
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

    def validate_package_questionnaires_unique # rubocop:disable Metrics/CyclomaticComplexity
      input_name = config.options[:qp_response_template_input]
      return if input_name.blank?

      parameters = FHIR.from_contents(send(input_name))
      expand_template_placeholders(parameters)

      earlier_bundle_canonicals = []
      repeated_canonicals = []
      package_bundles(parameters).each do |bundle|
        resources = bundle.entry.map(&:resource)
        questionnaires = resources.grep(FHIR::Questionnaire)
        questionnaire_responses = resources.grep(FHIR::QuestionnaireResponse)
        contained_questionnaires = questionnaire_responses.flat_map(&:contained).grep(FHIR::Questionnaire)

        entry_canonicals = questionnaires.select(&:url).map { |entry| questionnaire_canonical_url(entry) }
        contained_canonicals = contained_questionnaires.select(&:url).map { |copy| questionnaire_canonical_url(copy) }
        bundle_canonicals = (entry_canonicals + contained_canonicals).uniq

        bundle_canonicals.each do |canonical|
          repeated = earlier_bundle_canonicals.include?(canonical) ||
                     entry_canonicals.count(canonical) > 1 ||
                     contained_canonicals.count(canonical) > 1
          repeated_canonicals << canonical if repeated
        end
        earlier_bundle_canonicals.concat(bundle_canonicals)
      end

      assert repeated_canonicals.empty?,
             "Input '#{input_title(input_name)}' contains more than one copy of the following Questionnaire(s): " \
             "#{repeated_canonicals.uniq.join(', ')}. Each Questionnaire (url and version) can be in only one " \
             "'packagebundle', and only once as an entry in that bundle."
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
