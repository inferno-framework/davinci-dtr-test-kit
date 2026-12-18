# Requests made during the Resume an Expired Questionnaire scenario's two request waits.
RSpec.shared_context 'with resume expired requests' do
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:questionnaire_url) { 'https://inferno.healthit.gov/test-kits/davinci-dtr/Questionnaire/expiring-abc' }
  let(:expiry) { '2026-12-17T18:00:00.000Z' }

  def package_response(url: questionnaire_url, expires: nil)
    questionnaire = { resourceType: 'Questionnaire', url:, status: 'draft' }
    questionnaire[:effectivePeriod] = { end: expires } if expires
    { resourceType: 'Parameters',
      parameter: [{ name: 'packagebundle',
                    resource: { resourceType: 'Bundle', type: 'collection',
                                entry: [{ resource: questionnaire }] } }] }.to_json
  end

  def unchanged_response
    { resourceType: 'Parameters',
      parameter: [{ name: 'outcome',
                    resource: { resourceType: 'OperationOutcome',
                                issue: [{ severity: 'information', code: 'informational' }] } }] }.to_json
  end

  def create_qp_request(response_body:, wait_tag:, workflow_tag: nil)
    repo_create(
      :request,
      direction: 'incoming',
      url: 'http://example.org/fhir/Questionnaire/$questionnaire-package',
      test_session_id: test_session.id,
      result:,
      request_body: '{"resourceType": "Parameters"}',
      response_body:,
      status: 200,
      tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG, workflow_tag, wait_tag].compact
    )
  end

  def retrieved(response_body = package_response, workflow_tag: nil)
    create_qp_request(response_body:, wait_tag: DaVinciDTRTestKit::RESUME_BEFORE_PAUSE_TAG, workflow_tag:)
  end

  def resumed(response_body, workflow_tag: nil)
    create_qp_request(response_body:, wait_tag: DaVinciDTRTestKit::RESUME_AFTER_PAUSE_TAG, workflow_tag:)
  end

  # The test as configured in the Resume an Expired Questionnaire group, which scopes its requests
  # to the group's dtr_workflow_tag.
  def test_in_group(test_id)
    require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/dtr_full_ehr_workflow_resume_expired_group'
    Inferno::Repositories::Tests.new.all.find do |test|
      test.id.to_s.end_with?("dtr_full_ehr_v220_resume_expired-#{test_id}")
    end
  end
end
