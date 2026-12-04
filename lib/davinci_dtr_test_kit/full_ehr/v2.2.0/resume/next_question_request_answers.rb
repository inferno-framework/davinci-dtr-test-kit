require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  # Reads what a client sent and got back in $next-question requests: the answers in the
  # QuestionnaireResponse it sent, the Questionnaire it was completing, and whether Inferno marked the
  # response `completed`. Shared by the Resume a Questionnaire and Resume an Expired Questionnaire tests.
  module NextQuestionRequestAnswers
    include QuestionnaireHelper

    # The first answer to the item with this linkId, at any depth, as a string.
    def answer(request, link_id)
      questionnaire_response = request_questionnaire_response(request)
      return if questionnaire_response.nil?

      items = questionnaire_response.item + nested_questionnaire_response_items(questionnaire_response.item)
      item = items.find { |candidate| candidate.linkId == link_id }
      return if item.nil?

      item.answer.filter_map(&:value).first&.to_s.presence
    end

    def request_questionnaire_response(request)
      return if request.request_body.blank?

      questionnaire_response_from_next_question_request(FHIR.from_contents(request.request_body))
    rescue JSON::ParserError
      nil
    end

    # The canonical (url|version) of the Questionnaire contained in the QuestionnaireResponse sent.
    def request_questionnaire_canonical(request)
      questionnaire = contained_questionnaire_from_questionnaire_response(request_questionnaire_response(request))
      questionnaire_canonical_url(questionnaire) if questionnaire.present?
    end

    def completed?(request)
      return false if request.response_body.blank?

      questionnaire_response_from_next_question_response(FHIR.from_contents(request.response_body))
        &.status == 'completed'
    rescue JSON::ParserError
      false
    end
  end
end
