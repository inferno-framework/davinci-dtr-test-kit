require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/dtr_full_ehr_workflow_resume_expired_group'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowResumeExpired do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:client_id) { 'resume_expired_group_spec_client_id' }
  let(:inputs) { { client_id: } }
  let(:initial_wait) { group_wait('dtr_full_ehr_v220_resume_expired_initial_interaction_wait') }
  let(:relaunch_wait) { group_wait('dtr_full_ehr_v220_resume_expired_relaunch_interaction_wait') }
  let(:expiring_url) do
    'https://inferno.healthit.gov/test-kits/davinci-dtr/Questionnaire/inferno-resume-expired-adaptive-questionnaire'
  end

  def group_wait(test_suffix)
    Inferno::Repositories::Tests.new.all.find { |test| test.id.to_s.end_with?(test_suffix) }
  end

  def short_ids(runnables)
    runnables.map { |runnable| runnable.id.to_s.split('-').last }
  end

  it 'has no tester-provided Questionnaire input' do
    expect(described_class.available_inputs.keys.map(&:to_s).grep(/template/)).to be_empty
  end

  it 'extends the adaptive group with a second wait, without the completed check, and adds the scenario groups' do
    expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive)
    expect(short_ids(described_class.groups.first.children))
      .to eq(%w[dtr_full_ehr_v220_resume_expired_initial_interaction_wait
                dtr_full_ehr_v220_resume_expired_relaunch_interaction_wait
                dtr_full_ehr_v220_ui_display_and_interaction])
    expired_group = described_class.groups.find { |group| group.title == 'Expired Questionnaire' }
    expect(short_ids(expired_group.children))
      .to eq(%w[dtr_full_ehr_v220_resume_expired_saved_part_way
                dtr_full_ehr_v220_qp_changedsince
                dtr_full_ehr_v220_expired_questionnaire_not_continued
                dtr_full_ehr_v220_replacement_questionnaire_completed
                dtr_full_ehr_v220_expired_questionnaire_attestation])
  end

  it 'adds an optional $log-questionnaire-errors group whose tests are all optional' do
    log_group = described_class.groups.find { |group| group.title == '$log-questionnaire-errors' }

    expect(log_group).to be_optional
    expect(short_ids(log_group.children))
      .to eq(%w[dtr_full_ehr_v220_expired_questionnaire_reported dtr_full_ehr_v220_log_errors_request_validation])
    expect(log_group.children).to all(be_optional)
  end

  it 'claims spec-78 only in the CQL error group, not for the reused $log-questionnaire-errors validation' do
    log_group = described_class.groups.find { |group| group.title == '$log-questionnaire-errors' }
    validation = log_group.children.last

    expect(validation.verifies_requirements)
      .to eq(%w[hl7.fhir.us.davinci-dtr_2.2.0@oper-1 hl7.fhir.us.davinci-dtr_2.2.0@oper-3])
    expect(log_group.children.first.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-124'])
  end

  it 'follows the Resume a Questionnaire group in the Questionnaire Scenarios group' do
    scenarios = Inferno::Repositories::TestGroups.new.all.find do |group|
      group.id.to_s.end_with?('dtr_full_ehr_v220_questionnaire_workflows')
    end

    expect(short_ids(scenarios.groups).last(2))
      .to eq(%w[dtr_full_ehr_v220_workflow_resume dtr_full_ehr_v220_workflow_resume_expired])
  end

  it 'leaves the Resume a Questionnaire group unchanged' do
    expect(short_ids(DaVinciDTRTestKit::DTRFullEHRV220WorkflowResume.groups.first.children))
      .to eq(%w[dtr_full_ehr_v220_resume_initial_interaction_wait
                dtr_full_ehr_v220_resume_relaunch_interaction_wait
                dtr_full_ehr_v220_ui_display_and_interaction
                dtr_full_ehr_v220_adaptive_questionnaires_completed])
  end

  it 'tells the tester to save version 1 after question 1 during the first wait' do
    result = run(initial_wait, inputs)

    expect(result.result).to eq('wait')
    expect(result.result_message).to include("In this first step, do **not** complete\nthe Questionnaire:\n" \
                                             "- Launch DTR.\n" \
                                             "- Answer question 1 and continue the form to get the second question.\n" \
                                             '- Without answering question 2, save the draft response and close ' \
                                             'the DTR session.')
    expect(result.result_message).to include('I attest that question 1 was answered, the in-progress response ' \
                                             'was saved without an answer to question 2, and the DTR session was ' \
                                             'closed.')
  end

  it 'tells the tester to relaunch, not continue the expired response, and complete the new version' do
    result = run(relaunch_wait, inputs)

    expect(result.result).to eq('wait')
    expect(result.result_message).to include("- Relaunch DTR from the saved QuestionnaireResponse.\n")
    expect(result.result_message).to include('- Check that the DTR client tells you the saved Questionnaire and its ' \
                                             "recorded answers have\n  expired, and do not continue the saved " \
                                             'response.')
    expect(result.result_message).to include('- Complete the new version of the Questionnaire')
    expect(result.result_message).to include('I attest that DTR was relaunched from the saved QuestionnaireResponse, ' \
                                             'the saved response was not continued, and the new version of the ' \
                                             'Questionnaire was completed and saved to the EHR.')
    expect(result.result_message).to_not include('stopped')
  end

  it 'offers true and false links in both waits' do
    [initial_wait, relaunch_wait].each do |wait_test|
      result = run(wait_test, inputs)

      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_pass\?token=#{client_id}\) if the above statement is \*\*true\*\*\.})
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_fail\?token=#{client_id}\) if the above statement is \*\*false\*\*\.})
    end
  end

  it 'skips the second wait when the tester attested false to the first' do
    repo_create(:result, test_session_id: test_session.id, runnable: initial_wait.reference_hash, result: 'fail')

    result = run(relaunch_wait, inputs)

    expect(result.result).to eq('skip')
    expect(result.result_message)
      .to include("the previous step, 'Retrieve, partially complete, and save the Questionnaire', was not completed")
  end

  it 'tags the requests of each wait with the scenario and the step' do
    expect(initial_wait.config.options[:dtr_workflow_tag]).to eq('resume_expired')
    expect(initial_wait.config.options[:dtr_sub_workflow_tag]).to eq(DaVinciDTRTestKit::RESUME_BEFORE_PAUSE_TAG)
    expect(relaunch_wait.config.options[:dtr_sub_workflow_tag]).to eq(DaVinciDTRTestKit::RESUME_AFTER_PAUSE_TAG)
  end

  it 'leaves spec-123 to the tests that check it, not the relaunch wait' do
    expect(relaunch_wait.verifies_requirements).to be_empty
  end

  it 'expires the saved Questionnaire only in the relaunch wait' do
    expect(relaunch_wait.config.options[:qp_changedsince_response_template_fixture])
      .to eq('resume_expired/parameters_questionnaire_resume_expired_changedsince.json')
    expect(initial_wait.config.options[:qp_changedsince_response_template_fixture]).to be_nil
  end

  describe 'fixtures' do
    let(:options) { described_class.config.options }
    let(:loader) { DaVinciDTRTestKit::FixtureLoader.instance }
    let(:expander) do
      templates = loader[options[:nq_questionnaire_template_fixture]]
      Class.new do
        include DaVinciDTRTestKit::NextQuestionTemplateQuestionnaires
        include DaVinciDTRTestKit::PackageQuestionnaireTemplates

        define_method(:next_question_templates) { questionnaires_from_template_fixture(templates) }
      end.new
    end

    def expanded_package(fixture_path)
      parameters = FHIR.from_contents(loader[fixture_path].to_json)
      expander.expand_template_placeholders(parameters)
      parameters
    end

    def packaged_questionnaires(parameters)
      expander.package_bundles(parameters).map { |bundle| expander.package_questionnaires(bundle) }
    end

    it 'has two versions of one canonical URL, with different questions' do
      templates = expander.next_question_templates

      expect(templates.map { |template| [template.url, template.version] })
        .to eq([[expiring_url, '1.0.0'], [expiring_url, '2.0.0']])
      expect(templates.map { |template| template.item.map(&:linkId) })
        .to eq([%w[question-1 question-2], %w[version-2-question-1 version-2-question-2]])
    end

    it 'returns version 1 in the first package, as a Questionnaire and contained in the draft response' do
      questionnaires = packaged_questionnaires(expanded_package(options[:qp_response_template_fixture]))

      expect(questionnaires.length).to eq(1)
      expect(questionnaires.first.map { |questionnaire| [questionnaire.url, questionnaire.version] })
        .to eq([[expiring_url, '1.0.0'], [expiring_url, '1.0.0']])
    end

    it 'returns version 1 and version 2 in separate bundles of the changedsince package' do
      parameters = expanded_package('resume_expired/parameters_questionnaire_resume_expired_changedsince.json')

      expect(packaged_questionnaires(parameters).map { |bundle| bundle.map(&:version).uniq })
        .to eq([%w[1.0.0], %w[2.0.0]])
      draft_responses = expander.package_bundles(parameters).map do |bundle|
        bundle.entry.map(&:resource).grep(FHIR::QuestionnaireResponse).first
      end
      expect(draft_responses.map(&:questionnaire))
        .to eq(%w[#inferno-resume-expired-adaptive-questionnaire-v1 #inferno-resume-expired-adaptive-questionnaire-v2])
    end

    it 'derives each contained Questionnaire from its versioned canonical, as the payer server suite checks' do
      [options[:qp_response_template_fixture],
       'resume_expired/parameters_questionnaire_resume_expired_changedsince.json'].each do |fixture_path|
        expander.package_bundles(expanded_package(fixture_path)).each do |bundle|
          response = bundle.entry.map(&:resource).grep(FHIR::QuestionnaireResponse).first
          contained = response.contained.first

          expect(contained.derivedFrom).to eq(["#{contained.url}|#{contained.version}"])
        end
      end
    end
  end
end
