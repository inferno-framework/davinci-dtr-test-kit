require_relative '../../../tags'
require_relative 'expired_questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220ExpiredQuestionnaireReportedTest < Inferno::Test
    include ExpiredQuestionnaireHelper

    id :dtr_full_ehr_v220_expired_questionnaire_reported
    title 'Client reports the expired Questionnaire to the payer'
    description %(
      The DTR IG [recommends](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-124)
      that if an expired Questionnaire is retrieved when it wasn't explicitly requested by referring to
      a canonical version, but instead by passing in the relevant order(s) and/or context id, the DTR
      client report an error to the payer. The IG's operation for reporting Questionnaire errors to the
      payer is
      [`$log-questionnaire-errors`](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/OperationDefinition-log-questionnaire-errors.html).

      During this test, Inferno verifies that after it returned the saved Questionnaire as expired, the
      client sent a `$log-questionnaire-errors` request whose `questionnaire` parameter identifies the
      expired Questionnaire. The test is omitted if the client asked for the expired version explicitly
      (a `questionnaire` parameter with its versioned canonical) in each request that returned it, and
      skipped if Inferno never returned the Questionnaire as expired.
    )

    optional
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-124'

    run do
      skip_if expiring_packages.blank?, no_expired_questionnaire_message
      omit_if expiring_packages.all? { |package| explicitly_requested?(package) },
              'The client asked for the expired version of the Questionnaire explicitly, by its versioned ' \
              'canonical, so it is not expected to report an error.'

      log_requests = load_tagged_requests(*scenario_tags(CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG, RESUME_AFTER_PAUSE_TAG))
      reported = log_requests.any? { |request| reports_expired_questionnaire?(request) }

      assert reported,
             "The client did not report the expired Questionnaire (#{expired_canonicals.join(', ')}) to the " \
             'payer: no `$log-questionnaire-errors` request after the pause had a `questionnaire` parameter ' \
             'identifying it.'
    end

    # The request that returned the expired Questionnaires named each of them by its versioned canonical.
    def explicitly_requested?(package)
      requested = parameter_canonicals(package[:request].request_body, 'questionnaire')
      package[:expired].all? { |questionnaire| requested.include?(questionnaire_canonical_url(questionnaire)) }
    end

    # The canonical may leave out the version (oper-3 only recommends it), but must name the expired url,
    # and the expired version if it has one.
    def reports_expired_questionnaire?(request)
      parameter_canonicals(request.request_body, 'questionnaire').any? do |canonical|
        url, version = canonical.split('|', 2)
        expired_canonicals.any? do |expired|
          expired_url, expired_version = expired.split('|', 2)
          url == expired_url && (version.blank? || version == expired_version)
        end
      end
    end

    def parameter_canonicals(body, name)
      parameters = FHIR.from_contents(body.to_s)
      return [] unless parameters.is_a?(FHIR::Parameters)

      parameters.parameter.select { |param| param.name == name }.filter_map(&:valueCanonical)
    rescue JSON::ParserError
      []
    end
  end
end
