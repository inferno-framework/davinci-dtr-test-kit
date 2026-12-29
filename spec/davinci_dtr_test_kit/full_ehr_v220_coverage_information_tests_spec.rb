require 'davinci_dtr_test_kit/full_ehr/v2.2.0/coverage_information/coverage_information_inspect_display_test'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/coverage_information/coverage_information_inspect_flag_invalid_test'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/coverage_information/dtr_questionnaire_package_order_test'

RSpec.describe 'v2.2.0 Coverage Information scenario tests' do # rubocop:disable RSpec/DescribeClass
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:coverage_information_url) { 'http://hl7.org/fhir/us/davinci-crd/StructureDefinition/ext-coverage-information' }

  before do
    allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
  end

  def create_request(operation, tags:, request_body: '{}', response_body: '{}', status: 200)
    repo_create(
      :request,
      direction: 'incoming',
      url: "/custom/dtr_full_ehr_v220/fhir/Questionnaire/#{operation}",
      test_session_id: test_session.id,
      result:,
      request_body:,
      response_body:,
      tags:,
      status:
    )
  end

  def coverage_information(with_pa_number: true)
    details = [
      { url: 'coverage', valueReference: { reference: 'Coverage/cov015' } },
      { url: 'covered', valueCode: 'covered' },
      { url: 'date', valueDate: '2026-12-19' },
      { url: 'coverage-assertion-id', valueString: 'INFERNO-CA-0001' }
    ]
    details.insert(2, { url: 'pa-needed', valueCode: 'satisfied' }) if with_pa_number
    details << { url: 'satisfied-pa-id', valueString: 'INFERNO-PA-0001' } if with_pa_number
    { url: coverage_information_url, extension: details }
  end

  def create_nq_request(status: 'completed', extensions: [coverage_information], http_status: 200)
    response_body = { resourceType: 'QuestionnaireResponse', status:, extension: extensions }.to_json
    create_request('$next-question', tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG], response_body:,
                                     status: http_status)
  end

  describe DaVinciDTRTestKit::DTRFullEHRV220QuestionnairePackageOrderTest do
    let(:device_request) { { resourceType: 'DeviceRequest', id: 'devreqe0470', status: 'active', intent: 'order' } }

    def create_qp_request(*orders, status: 200)
      coverage = { name: 'coverage', resource: { resourceType: 'Coverage', id: 'cov015', status: 'active' } }
      order_parameters = orders.map { |order| { name: 'order', resource: order } }
      request_body = { resourceType: 'Parameters', parameter: [coverage] + order_parameters }.to_json
      create_request('$questionnaire-package', tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG], request_body:,
                                               status:)
    end

    it 'skips when no $questionnaire-package request was made' do
      result = run(described_class)

      expect(result.result).to eq('skip')
    end

    it 'fails when no request included an order' do
      create_qp_request

      result = run(described_class)

      expect(result.result).to eq('fail')
      expect(result.result_message).to include('No $questionnaire-package request included an `order` parameter')
    end

    it 'fails when the orders are not resources that the context extension can reference' do
      create_qp_request({ resourceType: 'CommunicationRequest', id: 'cr1', status: 'active' },
                        { resourceType: 'DeviceRequest', status: 'active', intent: 'order' })

      result = run(described_class)

      expect(result.result).to eq('fail')
      expect(result.result_message).to include('CommunicationRequest/cr1, a DeviceRequest with no id')
      expect(result.result_message).to include('none that the QuestionnaireResponse `context` extension')
    end

    it 'skips when no $questionnaire-package request got a successful response' do
      create_qp_request(device_request, status: 401)

      result = run(described_class)

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('with a successful response')
    end

    it 'does not count an order in a request that did not get a successful response' do
      create_qp_request(device_request, status: 401)
      create_qp_request

      result = run(described_class)

      expect(result.result).to eq('fail')
      expect(result.result_message).to include('No $questionnaire-package request included an `order` parameter')
    end

    it 'passes when a request included an order that the context extension can reference' do
      create_qp_request
      create_qp_request(device_request)

      result = run(described_class)

      expect(result.result).to eq('pass'), result.result_message
      expect(result.result_message).to include('DeviceRequest/devreqe0470')
    end
  end

  describe DaVinciDTRTestKit::DTRFullEHRV220CoverageInformationInspectDisplayTest do
    it 'is a visual inspection of spec-46 and spec-154' do
      expect(described_class.visual_inspection?).to be(true)
      expect(described_class.verifies_requirements)
        .to contain_exactly('hl7.fhir.us.davinci-dtr_2.2.0@spec-46', 'hl7.fhir.us.davinci-dtr_2.2.0@spec-154')
    end

    it 'skips when Inferno did not return a completed QuestionnaireResponse with coverage information' do
      create_nq_request(status: 'in-progress')
      create_nq_request(extensions: [])

      result = run(described_class)

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('nothing to inspect')
    end

    it 'skips when the completed QuestionnaireResponse came back with an error status' do
      create_nq_request(http_status: 400)

      result = run(described_class)

      expect(result.result).to eq('skip')
    end

    it 'asks the tester to inspect the order, listing the coverage information returned' do
      create_nq_request

      result = run(described_class)

      expect(result.result).to eq('wait')
      expect(result.result_message).to start_with('**Visual Inspection**:')
      expect(result.result_message).to include('open the order that DTR was launched for')
      expect(result.result_message).to include("  - `coverage`: `Coverage/cov015`\n  - `covered`: `covered`")
      expect(result.result_message).to include('  - `satisfied-pa-id`: `INFERNO-PA-0001`')
      expect(result.result_message).to match(%r{\[Click here\]\(\S+/resume_pass\?token=\h+\) if the DTR client behaves})
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_fail\?token=\h+\) if the DTR client does \*\*not\*\* behave})
    end

    it 'gives the tester 10 minutes to inspect the DTR client' do
      create_nq_request

      result = run(described_class)

      wait_timeout = Inferno::Repositories::TestRuns.new.find(result.test_run_id).wait_timeout
      expect(wait_timeout).to be_within(60).of(Time.now + 600)
    end

    it 'keeps the listed details nested under the confirmation, out of code-block indentation' do
      create_nq_request

      result = run(described_class)

      expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
    end
  end

  describe DaVinciDTRTestKit::DTRFullEHRV220CoverageInformationInspectFlagInvalidTest do
    it 'is a visual inspection of spec-44' do
      expect(described_class.visual_inspection?).to be(true)
      expect(described_class.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-44'])
    end

    it 'skips when the returned coverage information has no prior authorization number' do
      create_nq_request(extensions: [coverage_information(with_pa_number: false)])

      result = run(described_class)

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('did not return a prior authorization number')
    end

    it 'asks the tester to flag the returned prior authorization number as not valid' do
      create_nq_request

      result = run(described_class)

      expect(result.result).to eq('wait')
      expect(result.result_message).to start_with('**Visual Inspection**:')
      expect(result.result_message).to include('flag the prior authorization number `INFERNO-PA-0001`')
      expect(result.result_message).to include('shows that the prior authorization number')
    end

    it 'gives the tester 10 minutes to flag the number' do
      create_nq_request

      result = run(described_class)

      wait_timeout = Inferno::Repositories::TestRuns.new.find(result.test_run_id).wait_timeout
      expect(wait_timeout).to be_within(60).of(Time.now + 600)
    end

    it 'only considers requests tagged for the configured workflow' do
      scoped_test_class = Class.new(described_class) do
        id :scoped_coverage_information_inspect_flag_invalid_spec_test
        config options: { dtr_workflow_tag: 'coverage_information' }
      end
      tests_repo = Inferno::Repositories::Tests.new
      tests_repo.insert(scoped_test_class) unless tests_repo.exists?(scoped_test_class.id.to_s)
      create_nq_request

      result = run(scoped_test_class)

      expect(result.result).to eq('skip')
    end
  end
end
