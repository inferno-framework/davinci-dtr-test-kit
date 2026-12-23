require_relative '../../tags'

module DaVinciDTRTestKit
  module QuestionnaireHelper
    INFORMATION_ORIGIN_URL = 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/information-origin'.freeze

    ###########################################################################
    # Canonical URLs
    ###########################################################################

    def questionnaire_canonical_url(questionnaire)
      if questionnaire.version.present?
        "#{questionnaire.url}|#{questionnaire.version}"
      else
        questionnaire.url
      end
    end

    ###########################################################################
    # Categorizing Questionnaires
    ###########################################################################

    def adaptive_questionnaire?(questionnaire)
      questionnaire.extension.find do |extension|
        extension.valueBoolean != false &&
          extension.url == 'http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-questionnaireAdaptive'
      end
    end

    ###########################################################################
    # Display for Questionnaires
    ###########################################################################

    def questionnaire_display(questionnaire)
      canonical_url = questionnaire_canonical_url(questionnaire)
      title = questionnaire.title.present? ? questionnaire.title : questionnaire.name

      if title.present?
        "#{title} (#{canonical_url})"
      else
        canonical_url
      end
    end

    ###########################################################################
    # Generic Questionnaire Extraction ($questionnaire-package or $next-question)
    ###########################################################################

    def no_questionnaires_returned?(requests)
      questionnaires_from_operation_responses(requests).blank?
    end

    def questionnaires_from_operation_responses(requests, include_standard: true, include_adaptive: true)
      questionnaires = []

      parsed_operation_bodies(requests).each do |request, response|
        # pull out Questionnaires from requests ($q-p and $n-q)
        if response.is_a?(FHIR::QuestionnaireResponse)
          questionnaires << contained_questionnaire_from_questionnaire_response(response) if include_adaptive
        elsif response.is_a?(FHIR::Parameters)
          questionnaires.concat(questionnaires_from_operation_response_parameters(response, request, include_standard:,
                                                                                                     include_adaptive:))
        end
      end

      questionnaires.compact
    end

    def questionnaires_from_operation_response_parameters(parameters, request, include_standard: true,
                                                          include_adaptive: true)
      if request.url.include?('$questionnaire-package')
        questionnaires_from_questionnaire_package_output_parameters(parameters, include_standard:, include_adaptive:)
      elsif request.url.include?('$next-question')
        Array.wrap(include_adaptive ? questionnaire_from_next_question_output_parameters(parameters) : nil)
      end
    end

    ###########################################################################
    # $next-question extraction of QuestionnaireResponse and Questionnaire
    ###########################################################################

    def contained_questionnaire_from_questionnaire_response(questionnaire_response)
      questionnaire_response&.contained&.find do |contained_resource|
        contained_resource.is_a?(FHIR::Questionnaire)
      end
    end

    def questionnaire_from_next_question_output_parameters(parameters)
      return_parameter = parameters.parameter.find do |parameter|
        parameter.name == 'return' && parameter.resource.is_a?(FHIR::QuestionnaireResponse)
      end
      return nil unless return_parameter.present?

      contained_questionnaire_from_questionnaire_response(return_parameter.resource)
    end

    # $next-question has a single "return" out parameter typed as a Resource, so per the FHIR
    # spec (https://www.hl7.org/fhir/R4/operations.html#response) a conformant response is the
    # raw QuestionnaireResponse rather than a Parameters wrapper (see
    # dtr_next_question_response_validation_test); a Parameters-wrapped `return` is tolerated too.
    # Expects an already-parsed response body (a FHIR resource), not a raw request/JSON string.
    def questionnaire_response_from_next_question_response(response_body)
      case response_body
      when FHIR::QuestionnaireResponse
        response_body
      when FHIR::Parameters
        response_body.parameter.find do |parameter|
          parameter.name == 'return' && parameter.resource.is_a?(FHIR::QuestionnaireResponse)
        end&.resource
      end
    end

    def questionnaire_response_from_next_question_request(request_body)
      case request_body
      when FHIR::QuestionnaireResponse
        request_body
      when FHIR::Parameters
        request_body.parameter.find do |parameter|
          parameter.name == 'questionnaire-response' && parameter.resource.is_a?(FHIR::QuestionnaireResponse)
        end&.resource
      end
    end

    # Client-produced QuestionnaireResponses are only visible to Inferno as the bodies of
    # $next-question requests (either a bare QuestionnaireResponse or one wrapped in the
    # `questionnaire-response` parameter). Every tagged request contributes, not just each
    # workflow's final one: each carries a progressively fuller snapshot of the same response,
    # and must support coverage is cumulative across them.
    def questionnaire_responses_from_operation_requests(requests)
      parsed_operation_bodies(requests, body: :request_body).filter_map do |_request, request_body|
        questionnaire_response_from_next_question_request(request_body)
      end
    end

    # Inferno's must support check follows item.item nesting on its own, but not items nested
    # under answers (item.answer.item). To make item-level elements count at any depth, copy every
    # nested item (from either kind of nesting) to the top level of the QuestionnaireResponse it
    # came from. This modifies the given QuestionnaireResponses, so only pass ones parsed for the
    # current analysis.
    def flatten_questionnaire_response_items!(questionnaire_responses)
      questionnaire_responses.each do |questionnaire_response|
        questionnaire_response.item =
          Array.wrap(questionnaire_response.item) + nested_questionnaire_response_items(questionnaire_response.item)
      end
    end

    ###########################################################################
    # Answers and their information-origin
    ###########################################################################

    # The $next-question request whose response Inferno marked `completed`, which carries the final
    # answers. Requests are in the order they were received, so the search starts from the end.
    def completed_next_question_request(requests)
      completed_request, _completed_response = parsed_operation_bodies(requests).reverse.find do |_request, response|
        questionnaire_response_from_next_question_response(response)&.status == 'completed'
      end
      completed_request
    end

    # The QuestionnaireResponse the client sent in the $next-question request that completed the
    # Questionnaire. The test fails if it can't be read, because the request came from the client.
    def questionnaire_response_in_completed_request(completed_request)
      _request, request_resource = parsed_operation_bodies([completed_request], body: :request_body).first
      questionnaire_response = questionnaire_response_from_next_question_request(request_resource)
      assert questionnaire_response.present?,
             'The $next-question request that completed the Questionnaire does not contain a readable ' \
             'QuestionnaireResponse.'

      questionnaire_response
    end

    # The first answer to each question in a QuestionnaireResponse, by linkId. Questions can be nested
    # under other items or beneath an answer, so nested items are included.
    def answers_by_link_id(questionnaire_response)
      all_items = questionnaire_response.item + nested_questionnaire_response_items(questionnaire_response.item)
      all_items.each_with_object({}) do |item, answers|
        answers[item.linkId] ||= item.answer.first if item.answer.present?
      end
    end

    # A part ('source' or 'author') of an answer's information-origin extension, or nil if missing.
    def information_origin_part(answer, part_url)
      origin_extension = answer.extension.find { |extension| extension.url == INFORMATION_ORIGIN_URL }
      origin_extension&.extension&.find { |extension| extension.url == part_url }
    end

    ###########################################################################
    # Malformed CQL and $log-questionnaire-errors
    ###########################################################################

    # Whether the response to a $next-question request returned the item with the given linkId.
    def next_question_response_returned_item?(request, link_id)
      return false unless request.status == 200

      _request, response = parsed_operation_bodies([request]).first
      questionnaire = contained_questionnaire_from_questionnaire_response(
        questionnaire_response_from_next_question_response(response)
      )
      return false if questionnaire.nil?

      questionnaire_items_at_any_depth(questionnaire.item).any? { |item| item.linkId == link_id }
    end

    # For the $log-questionnaire-errors tests when the client sent no such request. The group's
    # `cql_error_item_link_id` option names the item with the malformed CQL. If a $next-question
    # response returned that item, the client saw the error and should have reported it, so the
    # test fails. Otherwise the client never saw the error, so the test is skipped.
    def fail_or_skip_without_log_errors_request
      link_id = config.options[:cql_error_item_link_id]
      next_question_tags = [CLIENT_NEXT_TAG]
      next_question_tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      error_item_returned = link_id.present? && load_tagged_requests(*next_question_tags).any? do |request|
        next_question_response_returned_item?(request, link_id)
      end

      assert !error_item_returned,
             "Inferno returned the item containing the malformed CQL (linkId '#{link_id}'), but the client " \
             'made no $log-questionnaire-errors request. Clients must report CQL errors to the payer.'

      skip 'No $log-questionnaire-errors request was made, and no $next-question response returned the item ' \
           'containing the malformed CQL, so the client had no error to report.'
    end

    ###########################################################################
    # $questionnaire-package extraction of Parameters, Bundle, Questionnaire
    ###########################################################################

    def questionnaire_package_output_parameters_from_operation_responses(requests)
      parsed_operation_bodies(requests).filter_map do |_request, response|
        response if response.is_a?(FHIR::Parameters)
      end
    end

    def questionnaire_package_bundles(parameters)
      parameters.parameter.filter_map do |parameter|
        parameter.resource if parameter.name == 'packagebundle' && parameter.resource.is_a?(FHIR::Bundle)
      end
    end

    def questionnaires_from_questionnaire_package_output_parameters(parameters, include_standard: true,
                                                                    include_adaptive: true)
      questionnaire_package_bundles(parameters).filter_map do |bundle|
        questionnaire_from_package_bundle(bundle, include_standard:, include_adaptive:)
      end
    end

    def questionnaire_from_package_bundle(bundle, include_standard: true, include_adaptive: true)
      bundle.entry.find do |entry|
        entry.resource.is_a?(FHIR::Questionnaire) &&
          (adaptive_questionnaire?(entry.resource) ? include_adaptive : include_standard)
      end&.resource
    end

    private

    # @param body [Symbol] :response_body or :request_body
    def parsed_operation_bodies(requests, body: :response_body)
      requests.filter_map do |request|
        next if request.public_send(body).blank?

        [request, FHIR.from_contents(request.public_send(body))]
      rescue JSON::ParserError
        nil # errors handled elsewhere
      end
    end

    # Every item below the top level of a QuestionnaireResponse, whether nested under
    # item.item or under item.answer.item, at any depth.
    def nested_questionnaire_response_items(items)
      Array.wrap(items).flat_map do |item|
        children = Array.wrap(item.item) + Array.wrap(item.answer).flat_map { |answer| Array.wrap(answer.item) }
        children + nested_questionnaire_response_items(children)
      end
    end

    # Every item of a Questionnaire, at any depth.
    def questionnaire_items_at_any_depth(items)
      Array.wrap(items).flat_map { |item| [item] + questionnaire_items_at_any_depth(item.item) }
    end
  end
end
