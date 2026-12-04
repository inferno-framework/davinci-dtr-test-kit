require 'spec_helper'
require 'davinci_dtr_test_kit/full_ehr/fixture_loader'

RSpec.describe DaVinciDTRTestKit::FixtureLoader do
  subject(:loader) { described_class.instance }

  before do
    # Reset the Singleton cache between examples
    loader.instance_variable_set(:@cache, {})
  end

  describe '#[]' do
    context 'when path is blank' do
      it 'returns nil' do
        expect(loader[nil]).to be_nil
        expect(loader['']).to be_nil
      end
    end

    context 'when the fixture file exists and is valid JSON' do
      let(:path) { 'dinner_static/questionnaire_dinner_order_static.json' }

      it 'returns a FHIR resource' do
        result = loader[path]
        expect(result).to be_a(FHIR::Model)
      end

      it 'caches the result on subsequent calls' do
        first_call = loader[path]
        allow(File).to receive(:read)
        second_call = loader[path]
        expect(File).to_not have_received(:read)
        expect(second_call).to equal(first_call)
      end
    end

    context 'when the fixture file does not exist' do
      it 'raises TestSuiteImplementationException with a descriptive message' do
        expect { loader['nonexistent/file.json'] }.to raise_error(
          Inferno::Exceptions::TestSuiteImplementationException,
          /File not found/
        )
      end
    end

    context 'when the fixture file contains invalid JSON' do
      before do
        allow(File).to receive(:read).and_return('not valid json {{{')
      end

      it 'raises TestSuiteImplementationException with a descriptive message' do
        expect { loader['dinner_static/questionnaire_dinner_order_static.json'] }.to raise_error(
          Inferno::Exceptions::TestSuiteImplementationException,
          /Invalid JSON in/
        )
      end
    end

    context 'when the fixture file contains a JSON array of FHIR resources' do
      let(:path) { 'resume_expired/resume_expired_adaptive_next_question_templates.json' }

      it 'returns an Array of FHIR resources in file order' do
        result = loader[path]

        expect(result).to be_an(Array)
        expect(result).to all(be_a(FHIR::Questionnaire))
        expect(result.map(&:version)).to eq(%w[1.0.0 2.0.0])
      end
    end

    context 'when the fixture file contains a JSON array with an entry that is not a FHIR resource' do
      before do
        allow(File).to receive(:read).and_return('[{"resourceType": "Questionnaire", "status": "draft"}, {"foo": 1}]')
      end

      it 'raises TestSuiteImplementationException with a descriptive message' do
        expect { loader['resume_expired/resume_expired_adaptive_next_question_templates.json'] }.to raise_error(
          Inferno::Exceptions::TestSuiteImplementationException,
          /does not contain a valid FHIR resource/
        )
      end
    end

    context 'when the fixture file contains an empty JSON array' do
      before do
        allow(File).to receive(:read).and_return('[]')
      end

      it 'raises TestSuiteImplementationException with a descriptive message' do
        expect { loader['resume_expired/resume_expired_adaptive_next_question_templates.json'] }.to raise_error(
          Inferno::Exceptions::TestSuiteImplementationException,
          /does not contain a valid FHIR resource/
        )
      end
    end

    context 'when the fixture file contains valid JSON but not a FHIR resource' do
      before do
        allow(File).to receive(:read).and_return('{"foo": "bar"}')
      end

      it 'raises TestSuiteImplementationException with a descriptive message' do
        expect { loader['dinner_static/questionnaire_dinner_order_static.json'] }.to raise_error(
          Inferno::Exceptions::TestSuiteImplementationException,
          /does not contain a valid FHIR resource/
        )
      end
    end
  end
end
