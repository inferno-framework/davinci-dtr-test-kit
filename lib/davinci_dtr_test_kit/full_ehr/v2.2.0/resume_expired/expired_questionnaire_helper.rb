require 'time'
require_relative '../../../tags'
require_relative '../../../cross_suite/canonical_matching'
require_relative '../../../cross_suite/v2.2.0/next_question_request_answers'

module DaVinciDTRTestKit
  # Finds what happened after the pause in the Resume an Expired Questionnaire scenario: the
  # $questionnaire-package responses that returned a Questionnaire whose effectivePeriod had already
  # ended, the Questionnaires in those responses that had not (the replacements), and the requests the
  # client made after them.
  module ExpiredQuestionnaireHelper
    include NextQuestionRequestAnswers
    include CanonicalMatching

    # Tags for requests of this scenario, optionally narrowed to one wait.
    def scenario_tags(operation_tag, sub_workflow_tag = nil)
      tags = [operation_tag]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      tags << sub_workflow_tag if sub_workflow_tag.present?
      tags
    end

    # One entry per $questionnaire-package response, made after the pause, that returned at least one
    # expired Questionnaire: { request:, expired: [Questionnaire], replacements: [Questionnaire] }.
    def expiring_packages
      @expiring_packages ||=
        parsed_operation_bodies(after_pause_package_requests).filter_map do |request, response|
          expiring_package(request, response)
        end
    end

    def after_pause_package_requests
      @after_pause_package_requests ||=
        load_tagged_requests(*scenario_tags(QUESTIONNAIRE_PACKAGE_TAG, RESUME_AFTER_PAUSE_TAG))
    end

    def expiring_package(request, response)
      return unless request.status == 200 && response.is_a?(FHIR::Parameters)

      questionnaires = questionnaires_from_questionnaire_package_output_parameters(response)
      expired, replacements = questionnaires.partition { |questionnaire| expired_at?(questionnaire, request) }
      { request:, expired:, replacements: } if expired.present?
    end

    # The Questionnaire's effectivePeriod ended before the request that returned it.
    def expired_at?(questionnaire, request)
      end_time = effective_period_end(questionnaire)
      end_time.present? && end_time < request_time(request)
    end

    def effective_period_end(questionnaire)
      value = questionnaire.effectivePeriod&.end
      Time.parse(value) if value.present?
    rescue ArgumentError
      nil
    end

    # The full timestamp: a client can send its next request within the same second, so a time
    # truncated to seconds (as Time#to_s gives) can't order them.
    def request_time(request)
      created_at = request.created_at
      created_at.is_a?(Time) ? created_at : Time.parse(created_at.to_s)
    end

    def first_expiry_time
      expiring_packages.map { |package| request_time(package[:request]) }.min
    end

    def expired_questionnaires
      expiring_packages.flat_map { |package| package[:expired] }
    end

    def expired_canonicals
      expired_questionnaires.map { |questionnaire| questionnaire_canonical_url(questionnaire) }.uniq
    end

    # The canonical names an expired Questionnaire: its url, and its version if the canonical has one.
    def expired_canonical?(canonical)
      canonical.present? && expired_questionnaires.any? { |questionnaire| canonical_matches?(questionnaire, canonical) }
    end

    def replacement_canonicals
      expiring_packages.flat_map { |package| package[:replacements] }.map { |q| questionnaire_canonical_url(q) }.uniq
    end

    def no_expired_questionnaire_message
      'Inferno did not return an expired Questionnaire after the pause. Inferno reports the saved ' \
        'Questionnaire as expired only in response to a $questionnaire-package request that includes ' \
        '`changedsince`, made while resuming.'
    end
  end
end
