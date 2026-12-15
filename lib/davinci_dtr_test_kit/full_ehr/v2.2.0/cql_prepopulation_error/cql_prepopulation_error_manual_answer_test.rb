require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220CQLPrepopulationErrorManualAnswerTest < Inferno::Test
    include QuestionnaireHelper

    id :dtr_full_ehr_v220_cql_prepopulation_error_manual_answer
    title 'The question with failed pre-population was answered manually'
    description %(
      When the CQL in a Questionnaire is only used to pre-populate answers and it can't be run, the DTR
      client must let the user continue and answer the affected questions themselves.

      Inferno's CQL Pre-population Error Questionnaire has one required question, **Patient Last Name**,
      whose `initialExpression` contains malformed CQL. During this test, Inferno uses the
      QuestionnaireResponse the client sent on the `$next-question` request that Inferno marked `completed`,
      and checks that:
      - the Questionnaire was completed, and
      - **Patient Last Name** has an answer.

      Because the question could not be pre-populated, its answer should have an
      [information-origin](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-information-origin.html)
      `source` of `manual`. Any other source fails this test. A missing information-origin extension only
      produces a warning, because the "Pre-populated Answers and Answer Origin" group checks that extension.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-79'

    INFORMATION_ORIGIN_URL = 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/information-origin'.freeze
    PREPOPULATION_ERROR_LINK_ID = 'prepopulation-error-last-name'.freeze

    run do
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      requests = load_tagged_requests(*tags)
      assert requests.present?, 'No $next-question requests were made, so the Questionnaire was never completed.'

      completed_request, _completed_response = parsed_operation_bodies(requests).reverse.find do |_request, response|
        questionnaire_response_from_next_question_response(response)&.status == 'completed'
      end
      assert completed_request.present?,
             'The Questionnaire was not completed: no $next-question request resulted in a completed ' \
             'QuestionnaireResponse. The user must be able to answer Patient Last Name manually and complete ' \
             'the form even though it could not be pre-populated.'

      _request, request_resource = parsed_operation_bodies([completed_request], body: :request_body).first
      questionnaire_response = questionnaire_response_from_next_question_request(request_resource)
      if questionnaire_response.nil?
        raise Inferno::Exceptions::TestSuiteImplementationException.new(
          'CQL pre-population error manual answer',
          'Inferno marked a $next-question response completed, but the QuestionnaireResponse in the ' \
          'matching request could not be read.'
        )
      end

      all_response_items =
        questionnaire_response.item + nested_questionnaire_response_items(questionnaire_response.item)
      response_item = all_response_items.find do |item|
        item.linkId == PREPOPULATION_ERROR_LINK_ID && item.answer.present?
      end
      answer = response_item&.answer&.first
      assert answer.present?,
             'The completed QuestionnaireResponse has no answer to `Patient Last Name` (linkId ' \
             "`#{PREPOPULATION_ERROR_LINK_ID}`)."

      origin_extension = answer.extension.find { |extension| extension.url == INFORMATION_ORIGIN_URL }
      source_extension = origin_extension&.extension&.find { |extension| extension.url == 'source' }
      source = source_extension&.value
      if source.nil?
        add_message('warning',
                    'The answer to `Patient Last Name` has no information-origin extension with a `source`, so ' \
                    'Inferno cannot confirm it was entered manually. Its source should be `manual`.')
      end

      assert source.nil? || source == 'manual',
             "The answer to `Patient Last Name` has information-origin source `#{source}`, but it should be " \
             '`manual` because its pre-population CQL is malformed and could not be run.'
    end
  end
end
